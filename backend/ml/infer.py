import base64
import io
import json
import os
import re
import sys
import warnings

import joblib
import pdfplumber

warnings.filterwarnings("ignore")

MODEL_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "notee_cue_ml.pkl")
BUNDLE = joblib.load(MODEL_PATH)

DOC_CLF = BUNDLE["doc_classifier"]
SAL_CLF = BUNDLE["salience_classifier"]
NER_VEC = BUNDLE["ner_vectorizer"]
NER_CLF = BUNDLE["ner_classifier"]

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
        for page in pdf.pages:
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

    # 1. Document classification
    probs = DOC_CLF.predict_proba([text[:6000]])[0]
    best_idx = int(probs.argmax())
    category = str(DOC_CLF.classes_[best_idx])
    confidence = round(float(probs[best_idx]), 3)

    # 2. Line salience scoring
    raw_lines = [
        re.sub(r"\s+", " ", ln).strip()
        for ln in text.splitlines()
        if len(ln.strip()) >= 2 and not re.fullmatch(r"[-_=|*•.]+", ln.strip())
    ]
    salient_lines = []
    if raw_lines:
        sal_probs = SAL_CLF.predict_proba(raw_lines)
        pos_col = list(SAL_CLF.classes_).index(1) if 1 in SAL_CLF.classes_ else -1
        scored = []
        for idx, ln in enumerate(raw_lines):
            p = float(sal_probs[idx][pos_col]) if pos_col >= 0 else 0.5
            # Light noise guardrail for cancellation/terms boilerplate
            if re.search(r"cancellation\s*(policy|charges)|terms\s*and\s*conditions|wkhtmltopdf|redbuddy|cashback", ln, re.I):
                p -= 0.5
            scored.append((p, idx, ln))
        scored.sort(key=lambda x: x[0], reverse=True)
        salient_lines = [ln for p, _, ln in scored if p >= 0.45][:8]
        if not salient_lines:
            salient_lines = [ln for _, _, ln in scored[:6]]

    # 3. NER entity extraction
    ner_entities = extract_ner_entities("\n".join(salient_lines) if salient_lines else text)

    # 4. Build concise title, summaryNotes, and 3 OLED glanceCards
    header = next((ln for ln in raw_lines if 4 <= len(ln) <= 52 and not ln.isdigit()), "")
    title = header or (re.sub(r"\.[^.]+$", "", filename) if filename else category.title())

    summary_lines = []
    for k, vals in ner_entities.items():
        summary_lines.append(f"{k}: {', '.join(vals[:2])}")
    for ln in salient_lines:
        if len(summary_lines) >= 6:
            break
        if ln not in summary_lines:
            summary_lines.append(ln)
    summary_notes = "\n".join(summary_lines[:6])

    card_candidates = []
    for key in ("EVENT", "TASK", "MED", "LOC", "DATE", "TIME", "FEE", "ALLERGY"):
        for val in ner_entities.get(key, []):
            card_candidates.append(shorten_for_oled(val))
    for ln in salient_lines:
        card_candidates.append(shorten_for_oled(ln))

    glance_cards = []
    for c in card_candidates:
        if c and c not in glance_cards:
            glance_cards.append(c)
        if len(glance_cards) == 3:
            break
    for fb in (shorten_for_oled(title), "CHECK NOTEE APP", "NOTEE CUE READY"):
        if len(glance_cards) == 3:
            break
        if fb and fb not in glance_cards:
            glance_cards.append(fb)
    while len(glance_cards) < 3:
        glance_cards.append("CHECK NOTEE APP")

    due_date, due_time = parse_due_iso("\n".join(salient_lines) or text)
    priority = "high" if (due_date or due_time or category in {"travel", "invoice", "medical"}) else "medium"

    return {
        "category": category,
        "confidence": confidence,
        "title": title,
        "summaryNotes": summary_notes,
        "glanceCards": glance_cards[:3],
        "details": {
            "entities": ner_entities,
            "salientLines": salient_lines[:4],
        },
        "dueDate": due_date,
        "dueTime": due_time,
        "priority": priority,
        "modelSource": "colab_pkl",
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
                sys.stdout.write(json.dumps({"id": req.get("id") if isinstance(req, dict) else None, "ok": False, "error": str(exc)}) + "\n")
                sys.stdout.flush()
    else:
        payload = json.loads(sys.stdin.read() or "{}")
        print(json.dumps(predict_document(payload)))


if __name__ == "__main__":
    main()
