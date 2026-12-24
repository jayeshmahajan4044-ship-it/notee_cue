import base64
import io
import json
import math
import os
import re
import sys
import warnings
from collections import Counter

import joblib
import pdfplumber

warnings.filterwarnings("ignore")

MODEL_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "notee_cue_ml.pkl")
BUNDLE = joblib.load(MODEL_PATH)

SAL_CLF = BUNDLE["salience_classifier"]
NER_VEC = BUNDLE["ner_vectorizer"]
NER_CLF = BUNDLE["ner_classifier"]

# Cross-version sklearn compatibility guard (1.8.0 pkl loaded on 1.6.x)
for _est in (getattr(SAL_CLF, "named_steps", {}).get("clf", SAL_CLF), NER_CLF):
    if not hasattr(_est, "multi_class"):
        _est.multi_class = "auto"

OLED_ABBREV = [
    (re.compile(r"\bBOARDING\b"), "BRD"),
    (re.compile(r"\bDROPPING\b"), "DRP"),
    (re.compile(r"\bDEPARTURE\b"), "DEP"),
    (re.compile(r"\bDEPARTS\b"), "DEP"),
    (re.compile(r"\bARRIVAL\b"), "ARR"),
    (re.compile(r"\bPLATFORM\b"), "PF"),
    (re.compile(r"\bTERMINAL\b"), "T"),
    (re.compile(r"\bJUNCTION\b"), "JN"),
    (re.compile(r"\bSTATION\b"), "STN"),
    (re.compile(r"\bAIRPORT\b"), "APT"),
    (re.compile(r"\bBOOKING\b"), "BK"),
    (re.compile(r"\bCONFIRMATION\b"), "CONF"),
    (re.compile(r"\bINVOICE\b"), "INV"),
    (re.compile(r"\bRECEIPT\b"), "RCPT"),
    (re.compile(r"\bAPPOINTMENT\b"), "APPT"),
    (re.compile(r"\bMEETING\b"), "MTG"),
    (re.compile(r"\bPASSWORD\b"), "PASS"),
    (re.compile(r"\bNUMBER\b"), "NO"),
    (re.compile(r"\bTICKET\b"), "TKT"),
    (re.compile(r"\bRS\.?\s*"), "RS "),
    (re.compile(r"\bINR\s*"), "RS "),
    (re.compile(r"\s+TO\s+"), "->"),
]
FILLER = {"THE", "AT", "ON", "IN", "FOR", "WITH", "OF", "AND", "A", "AN"}
NOISE_RE = re.compile(
    r"(?:\b(?:cancellation\s*(?:policy|charges)|inclusive\s+of\s+gst|"
    r"excluding\s+gst|how\s+to\s+cancel|my\s+bookings|need\s+help|redbuddy|24x7\s+support|"
    r"terms\s+and\s+conditions|cashback|wallet\s+balance|hurray|wkhtmltopdf|qt\s*\d|"
    r"adobe\s+identity|computer\s+generated|photo\s+id\s+proof|follow\s+us|thank\s+you\s+for\s+shopping|"
    r"goods\s+once\s+sold|think\s+before\s+you\s+print|unsubscribe|all\s+rights\s+reserved|privacy\s+policy|"
    r"online\s+ticketing\s+platform)\b|\(\d+%\)|^\s*(?:\(\d+\)|\d+\.)\s+.{45,})",
    re.I,
)


def shorten_for_oled(text: str, max_len: int = 21) -> str:
    s = re.sub(r"\|", " ", str(text or ""))
    s = s.replace("₹", "RS ").replace("€", "EUR ")
    s = re.sub(r"[^\x20-\x7E]", " ", s).upper()
    s = re.sub(r"\s+", " ", s).strip()
    if not s:
        return "CHECK NOTEE APP"
    if len(s) <= max_len:
        return s
    for pat, rep in OLED_ABBREV:
        s = re.sub(r"\s+", " ", pat.sub(rep, s)).strip()
        if len(s) <= max_len:
            return s
    words = [w for w in s.split(" ") if w not in FILLER or any(c.isdigit() for c in w)]
    s = " ".join(words).strip()
    if len(s) <= max_len:
        return s
    s = re.sub(r"\s*->\s*", "->", s)
    if len(s) <= max_len:
        return s
    cut = s[:max_len]
    sp = cut.rfind(" ")
    return cut[:sp].strip() if sp >= 10 else cut.strip()


def extract_pdf_text(pdf_bytes: bytes) -> str:
    pages = []
    with pdfplumber.open(io.BytesIO(pdf_bytes)) as pdf:
        for page in pdf.pages[:4]:
            clean_page = page.dedupe_chars(tolerance=1)
            txt = clean_page.extract_text() or ""
            if txt.strip():
                pages.append(txt)
    return "\n".join(pages)


def build_ner_features(tokens):
    feats = []
    for i, tok in enumerate(tokens):
        prev_w = tokens[i - 1].lower() if i > 0 else ""
        next_w = tokens[i + 1].lower() if i + 1 < len(tokens) else ""
        feats.append(
            {
                "word": tok.lower(),
                "prev_word": prev_w,
                "next_word": next_w,
                "is_numeric": int(any(c.isdigit() for c in tok)),
                "is_upper": int(tok.isupper() and len(tok) > 1),
                "has_symbol": int(any(not c.isalnum() for c in tok)),
                "has_colon": int(":" in tok),
                "has_slash_dash": int("/" in tok or "-" in tok),
                "has_currency": int(any(c in tok for c in "$₹€") or tok.lower() in {"rs", "rs.", "inr", "usd"}),
            }
        )
    return feats


def extract_ner_entities(text: str):
    tokens = re.findall(r"[A-Za-z0-9$₹€.,:/#-]+", text)
    if not tokens:
        return {}
    X = NER_VEC.transform(build_ner_features(tokens[:500]))
    tags = NER_CLF.predict(X)

    entities = {}
    cur_label = None
    cur_words = []

    def flush():
        nonlocal cur_label, cur_words
        if cur_label and cur_words:
            val = " ".join(cur_words).strip(" ,;:-")
            if val:
                entities.setdefault(cur_label, [])
                if val not in entities[cur_label]:
                    entities[cur_label].append(val)
        cur_label = None
        cur_words = []

    for tok, tag in zip(tokens[:500], tags):
        if tag == "O":
            flush()
        elif tag.startswith("B-"):
            flush()
            cur_label = tag[2:]
            cur_words = [tok]
        elif tag.startswith("I-") and cur_label == tag[2:]:
            cur_words.append(tok)
        else:
            flush()
    flush()
    return entities


def extract_urgent_action_facts(raw_lines, full_text):
    """Extracts immediate, human-urgency facts ('user in a hurry') first:
    1. Where & When (Route/Destination + Departure/Start Time, excluding Dropping/Arrival)
    2. Physical Access (Seat / Coach / Gate / Platform / Room / Token / Boarding Point)
    3. Verification / Key Value (Amount Due, Password/PIN, short PNR)
    """
    facts = []
    cards = []

    # 1. Route / Destination
    route_m = re.search(
        r"\b([A-Z][a-zA-Z]{2,14})\s*(?:->|-|to)\s*([A-Z][a-zA-Z]{2,14})(?=\s+on\b|\s*,|\s*$|\s+\d)",
        full_text,
    ) or re.search(r"\b([A-Z]{3})\s*(?:->|-|TO)\s*([A-Z]{3})\b", full_text)
    if route_m and route_m.group(1).lower() not in {"jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec", "mon", "tue", "wed", "thu", "fri", "sat", "sun", "ac", "non", "net", "tax"}:
        route = f"{route_m.group(1)} -> {route_m.group(2)}"
        facts.append(("route", 98.0, f"Route: {route}"))
        cards.append((98.0, shorten_for_oled(route)))

    # 2. Departure / Appointment / Exam / Due Date & Time (NEVER Dropping / Arrival)
    dep_dt = ""
    for i, ln in enumerate(raw_lines):
        if re.search(r"\bdropping\b|\barrival\b|\bcheck-?out\b", ln, re.I):
            continue
        if re.search(r"\b(journey\s*date|departure|departs|boarding|check-?in|showtime|exam\s*date|appointment|due\s*date|meeting|time)\b", ln, re.I):
            window = f"{ln} {raw_lines[i + 1] if i + 1 < len(raw_lines) else ''}"
            tm = re.search(r"\b([01]?\d|2[0-3]):[0-5]\d(?:\s?[AP]M)?\b", window, re.I)
            dm = re.search(r"\b(\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?)\b", window)
            if tm or dm:
                dep_dt = " ".join(p for p in [dm.group(1) if dm else "", tm.group(0).upper() if tm else ""] if p)
                compact = " ".join(
                    p for p in [
                        re.sub(r"/20\d{2}$", "", dm.group(1)) if dm else "",
                        re.sub(r"\s+(AM|PM)$", r"\1", tm.group(0).upper()) if tm else "",
                    ] if p
                )
                facts.append(("time", 96.0, f"When: {dep_dt}"))
                cards.append((96.0, shorten_for_oled(compact)))
                break

    # 3. Seat / Coach / Gate / Platform / Room / Token (including multi-line table cells like Seat no -> C)
    seat_val = ""
    coach_seat = re.search(r"\bCoach\s*[:#-]?\s*([A-Z0-9]{1,4})\b.*?\b(?:Seat|Berth)\s*(?:no\.?)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b", full_text, re.I)
    gate_seat = re.search(r"\bGate\s*[:#-]?\s*([A-Z0-9]{1,4})\b.*?\bSeat\s*(?:no\.?)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b", full_text, re.I)
    seat_direct = re.search(r"\b(?:Seat|Gate|Platform|Room|Screen|Token)\s*(?:no\.?|number)?\s*[:#-]?\s*([A-Z0-9]{1,5})\b", full_text, re.I)
    if coach_seat:
        seat_val = f"COACH {coach_seat.group(1).upper()} SEAT {coach_seat.group(2).upper()}"
    elif gate_seat:
        seat_val = f"GATE {gate_seat.group(1).upper()} SEAT {gate_seat.group(2).upper()}"
    elif seat_direct and seat_direct.group(1).upper() not in {"NO", "IS", "ON", "BASIS", "ALLOWED", "S", "DETAILS"}:
        label_word = re.match(r"[A-Za-z]+", seat_direct.group(0)).group(0).upper()
        seat_val = f"{label_word} {seat_direct.group(1).upper()}"
    else:
        for i, ln in enumerate(raw_lines):
            if re.search(r"\bseat\s*no\b", ln, re.I):
                for j in range(i + 1, min(i + 5, len(raw_lines))):
                    cell = raw_lines[j].strip()
                    m_cell = re.search(r"(?:^|\s)([A-Z]\d{0,2}|\d{1,2}[A-Z]?)$", cell)
                    if m_cell and m_cell.group(1).upper() not in {"MALE", "FEMALE", "YRS", "AGE"}:
                        seat_val = f"SEAT {m_cell.group(1).upper()}"
                        break
                if seat_val:
                    break
    if seat_val:
        facts.append(("seat", 95.0, f"Seat/Spot: {seat_val}"))
        cards.append((95.0, shorten_for_oled(seat_val)))

    # 4. Boarding Point / Venue / Landmark
    for i, ln in enumerate(raw_lines):
        if re.search(r"\b(boarding\s*point|landmark|venue)\b", ln, re.I):
            cleaned = re.sub(r".*\b(boarding\s*point|landmark|venue)\s*[:#-]?\s*", "", ln, flags=re.I).strip()
            if len(cleaned) >= 4 and not re.fullmatch(r"[\d\s+()-]+", cleaned):
                facts.append(("boarding", 90.0, f"Location: {cleaned}"))
                cards.append((90.0, shorten_for_oled(f"BRD {cleaned}")))
                break

    # 5. Amount / Fare / Total Due (user-relevant cost)
    amt_m = re.search(
        r"\b(?:Grand\s*Total|Total\s*(?:Due|Amount|Payable|Paid)?|Net\s*Payable|Amount\s*(?:Due|Payable)?|Ticket\s*Price|Fare)\s*[:#-]?\s*((?:Rs\.?|INR|₹|\$|€)\s*[0-9,]+(?:\.\d{1,2})?)",
        full_text,
        re.I,
    ) or re.search(r"((?:Rs\.?|INR|₹|\$|€)\s*[0-9,]+(?:\.\d{1,2})?)", full_text, re.I)
    if amt_m:
        amt = amt_m.group(1).strip()
        facts.append(("amount", 82.0, f"Amount: {amt}"))
        cards.append((82.0, shorten_for_oled(amt)))

    # 6. Short PNR / Passcode / SSID / Tracking / Roll / Invoice Ref
    pnr_m = re.search(r"\bPNR\s*(?:No\.?|Number)?\s*[:#-]?\s*([A-Z0-9]{4,12})\b", full_text, re.I)
    if pnr_m:
        pnr = f"PNR {pnr_m.group(1).upper()}"
        facts.append(("pnr", 78.0, f"PNR: {pnr_m.group(1).upper()}"))
        cards.append((78.0, shorten_for_oled(pnr)))

    ref_m = re.search(
        r"\b(?:Invoice\s*(?:No\.?|Number|#)|Order\s*(?:ID|No|#)|Tracking\s*(?:ID|No)?|AWB|Roll\s*(?:No\.?)|Policy\s*(?:No\.?|#)|Meeting\s*ID)\s*[:#-]?\s*([A-Z0-9-]{4,18})\b",
        full_text,
        re.I,
    )
    if ref_m:
        val = ref_m.group(1).upper()
        facts.append(("ref", 84.0, f"Ref: {val}"))
        cards.append((84.0, shorten_for_oled(f"REF {val}")))

    ssid_m = re.search(r"\b(?:(?:Network\s+)?SSID|Network)\s*[:#-]?\s*([A-Za-z0-9_.-]{3,24})", full_text, re.I)
    if ssid_m:
        facts.append(("ssid", 92.0, f"Wi-Fi: {ssid_m.group(1)}"))
        cards.append((92.0, shorten_for_oled(f"WIFI {ssid_m.group(1)}")))

    pass_m = re.search(r"\b(?:Password|Pass\s*Key|Passcode|PIN)\s*[:#-]\s*(\S{4,24})", full_text, re.I)
    if pass_m:
        facts.append(("pass", 90.0, f"Pass: {pass_m.group(1)}"))
        cards.append((90.0, shorten_for_oled(f"PASS {pass_m.group(1)}")))

    return facts, cards


def rank_lines_by_importance(lines):
    """Ranks every line in descending order of importance using:
    1. Trained ML salience probability
    2. Universal entity & key-value richness
    3. Document-wide TF-IDF centrality
    """
    if not lines:
        return []

    sal_probs = SAL_CLF.predict_proba(lines)
    pos_col = list(SAL_CLF.classes_).index(1) if 1 in SAL_CLF.classes_ else -1

    # Word DF for TF-IDF centrality
    doc_words = [re.findall(r"[a-z]{3,}", ln.lower()) for ln in lines]
    df = Counter(w for ws in doc_words for w in set(ws))
    n_lines = len(lines)

    ranked = []
    for idx, ln in enumerate(lines):
        if NOISE_RE.search(ln):
            continue

        ml_prob = float(sal_probs[idx][pos_col]) if pos_col >= 0 else 0.5
        score = ml_prob * 45.0

        # Universal entity & structural importance signals
        if re.search(r"^[A-Za-z][A-Za-z0-9\s/.-]{2,24}:\s*\S+", ln):
            score += 18.0
        if re.search(r"\b(?:[01]?\d|2[0-3]):[0-5]\d(?:\s?[AP]M)?\b", ln, re.I):
            score += 22.0
        if re.search(r"\b\d{1,2}[/-]\d{1,2}[/-]\d{2,4}\b|\b\d{1,2}\s+(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b", ln, re.I):
            score += 18.0
        if re.search(r"(?:rs\.?|inr|₹|\$|€)\s*\d+", ln, re.I):
            score += 16.0
        if re.search(r"\b(?:pnr|invoice|bill|order|tracking|awb|roll|policy|account|seat|gate|coach|room|token|ssid|pass(?:word)?|pin|ref)\b", ln, re.I):
            score += 18.0
        if re.search(r"\b[A-Za-z]{3,}\s*(?:->|-|to)\s*[A-Za-z]{3,}\b", ln, re.I):
            score += 16.0
        if idx < 3:
            score += 8.0
        if re.search(r"\bdropping\b", ln, re.I):
            score -= 14.0
        if len(ln) > 140:
            score -= 10.0

        # TF-IDF centrality
        centrality = sum(math.log((n_lines + 1) / (df[w] + 1)) for w in doc_words[idx])
        score += min(12.0, centrality * 0.6)

        ranked.append((round(score, 2), idx, ln))

    ranked.sort(key=lambda x: x[0], reverse=True)
    return ranked


def parse_due_iso(text: str):
    due_date = None
    due_time = None
    m_date = re.search(r"\b(\d{1,2})[/-](\d{1,2})[/-](20\d{2})\b", text)
    if m_date:
        d, m, y = m_date.group(1).zfill(2), m_date.group(2).zfill(2), m_date.group(3)
        if 1 <= int(m) <= 12 and 1 <= int(d) <= 31:
            due_date = f"{y}-{m}-{d}"
    else:
        m_iso = re.search(r"\b(20\d{2})-(\d{2})-(\d{2})\b", text)
        if m_iso:
            due_date = m_iso.group(0)

    m_time = re.search(r"\b([01]?\d|2[0-3]):([0-5]\d)(?:\s*(AM|PM))?\b", text, re.I)
    if m_time:
        hh = int(m_time.group(1))
        mm = m_time.group(2)
        ap = (m_time.group(3) or "").upper()
        if ap == "PM" and hh < 12:
            hh += 12
        elif ap == "AM" and hh == 12:
            hh = 0
        due_time = f"{hh:02d}:{mm}"
    return due_date, due_time


def infer_open_topic(text: str, filename: str) -> str:
    head = f"{filename} {text[:800]}".lower()
    patterns = [
        (r"\b(flight|boarding\s*pass|airline)\b", "Flight"),
        (r"\b(train|irctc|rajdhani|shatabdi|coach|berth)\b", "Train"),
        (r"\b(bus|redbus|sleeper|boarding\s*point)\b", "Bus"),
        (r"\b(tax\s*invoice|invoice|purchase\s*order)\b", "Invoice"),
        (r"\b(receipt|cash\s*memo|supermarket)\b", "Receipt"),
        (r"\b(prescription|rx|clinic|hospital|patient|diagnosis)\b", "Medical"),
        (r"\b(admit\s*card|hall\s*ticket|exam|university|roll\s*no)\b", "Academic"),
        (r"\b(tracking|awb|shipment|courier|delivery)\b", "Shipping"),
        (r"\b(agreement|contract|lease|policy|warranty|nda)\b", "Legal"),
        (r"\b(meeting|zoom|google\s*meet|teams|appointment)\b", "Meeting"),
        (r"\b(electricity|broadband|credit\s*card|due\s*date)\b", "Bill"),
    ]
    for pat, label in patterns:
        if re.search(pat, head):
            return label
    return "Document"


def predict_document(payload: dict) -> dict:
    text = (payload.get("text") or "").strip()
    filename = (payload.get("filename") or "").strip()
    file_b64 = (payload.get("fileBase64") or "").strip()

    if file_b64:
        cleaned = re.sub(r"^data:[^;]+;base64,", "", file_b64)
        raw_bytes = base64.b64decode(cleaned)
        if filename.lower().endswith(".pdf") or raw_bytes[:4] == b"%PDF":
            pdf_text = extract_pdf_text(raw_bytes)
            if pdf_text.strip():
                text = pdf_text.strip()
        elif not text:
            text = raw_bytes.decode("utf-8", errors="ignore").strip()

    if not text:
        raise ValueError("No readable text or PDF content provided")

    raw_lines = [
        re.sub(r"\s+", " ", ln).strip()
        for ln in text.splitlines()
        if len(ln.strip()) >= 1 and not re.fullmatch(r"[-_=|*•.]+", ln.strip())
    ]

    # 1. Extract immediate user-in-a-hurry action facts (Route, Time, Seat/Gate, Location, Amount, PNR)
    urgent_facts, urgent_cards = extract_urgent_action_facts(raw_lines, text)

    # 2. Rank remaining lines by ML importance (excluding long T&Cs / dropping / admin clutter)
    ranked = rank_lines_by_importance([ln for ln in raw_lines if len(ln) >= 2])
    ordered_important = [ln for _, _, ln in ranked]

    top_text = "\n".join(ordered_important[:10]) if ordered_important else text
    ner_entities = extract_ner_entities(top_text)

    header = next((ln for ln in raw_lines if 4 <= len(ln) <= 52 and not ln.isdigit()), "")
    category = infer_open_topic(text, filename)
    title = header or (re.sub(r"\.[^.]+$", "", filename) if filename else category)

    # Merge urgent user-need facts first, then top ML-ranked lines without duplicates
    summary_list = [txt for _, _, txt in sorted(urgent_facts, key=lambda x: x[1], reverse=True)]
    for ln in ordered_important:
        if len(summary_list) >= 8:
            break
        if re.search(r"\bdropping\b", ln, re.I):
            continue
        if not any(ln.lower()[:18] in s.lower() for s in summary_list):
            summary_list.append(ln)
    summary_notes = "\n".join(summary_list[:8]) if summary_list else text[:500]

    # All important cards for the 128x64 OLED (up to 8 cards, sorted strictly by user urgency)
    card_candidates = [c for _, c in sorted(urgent_cards, key=lambda x: x[0], reverse=True)]
    for ln in ordered_important[:6]:
        card_candidates.append(shorten_for_oled(ln))

    glance_cards = []
    for c in card_candidates:
        if c and c not in glance_cards:
            glance_cards.append(c)
        if len(glance_cards) >= 8:
            break
    if not glance_cards:
        glance_cards.append(shorten_for_oled(title) or "CHECK NOTEE APP")

    due_date, due_time = parse_due_iso("\n".join([txt for _, _, txt in urgent_facts]) or top_text)
    top_score = urgent_facts[0][1] if urgent_facts else (ranked[0][0] if ranked else 0.0)
    priority = "high" if (due_date or due_time or top_score >= 60.0) else "medium"

    return {
        "category": category,
        "confidence": round(min(0.99, top_score / 100.0), 3),
        "title": title,
        "summaryNotes": summary_notes,
        "glanceCards": glance_cards,
        "details": {
            "entities": ner_entities,
            "rankedItems": [{"score": s, "text": txt} for _, s, txt in urgent_facts]
            + [{"score": s, "text": ln} for s, _, ln in ranked[:5]],
        },
        "dueDate": due_date,
        "dueTime": due_time,
        "priority": priority,
        "modelSource": "open_pkl",
    }


def main():
    if "--server" in sys.argv:
        for raw_line in sys.stdin:
            raw_line = raw_line.strip()
            if not raw_line:
                continue
            try:
                req = json.loads(raw_line)
                req_id = req.get("id")
                result = predict_document(req.get("payload", {}))
                sys.stdout.write(json.dumps({"id": req_id, "ok": True, "data": result}) + "\n")
                sys.stdout.flush()
            except Exception as exc:
                sys.stdout.write(
                    json.dumps(
                        {
                            "id": req.get("id") if isinstance(req, dict) else None,
                            "ok": False,
                            "error": str(exc),
                        }
                    )
                    + "\n"
                )
                sys.stdout.flush()
    else:
        payload = json.loads(sys.stdin.read() or "{}")
        print(json.dumps(predict_document(payload)))


if __name__ == "__main__":
    main()
