import os
import re
import warnings

import joblib
from sklearn.feature_extraction import DictVectorizer
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import train_test_split
from sklearn.metrics import accuracy_score, f1_score
from sklearn.pipeline import Pipeline

warnings.filterwarnings("ignore")

MODEL_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "notee_cue_ml.pkl")

# Open-domain line-level importance dataset (1 = important actionable info, 0 = boilerplate/noise)
SALIENCE_SAMPLES = [
    # Important (1) - across all domains
    ("Pune-Shirpur on Thursday, 10 December 2026", 1),
    ("Journey Date and Time 10/12/2026, 07:50 PM", 1),
    ("Ticket Number: TVD592612517 | PNR No: 124688", 1),
    ("Passenger Details Seat no Jayesh C", 1),
    ("Boarding Point Kharadi Bypass Ranka Jwellary", 1),
    ("Ticket Price Rs. 630.0", 1),
    ("Flight 6E 2041 DEL to BOM Departure 08:15 AM", 1),
    ("Boarding Gate 24B Seat 12A PNR X9K4LP", 1),
    ("Train No 12951 Mumbai Rajdhani Coach B4 Seat 36", 1),
    ("Platform 4 Departure 17:00", 1),
    ("Invoice No: INV-3337 Total Due $93.50", 1),
    ("Due Date January 31, 2016", 1),
    ("Order Number 12345 Sub Total $85.00", 1),
    ("MSEDCL Electricity Bill Due Date 25 Dec 2026 Amount Payable Rs 1840", 1),
    ("Consumer No 170029384712", 1),
    ("Zoom Meeting ID 849 2019 4412 Passcode 928174", 1),
    ("Sprint Planning Today 04:00 PM meet.google.com/abc-defg-hij", 1),
    ("Tab Augmentin 625mg - 1 tab twice daily for 5 days", 1),
    ("Follow-up Appointment: 28/12/2026 10:30 AM Token: 19", 1),
    ("University Exam Admit Card Roll No: CS2026042", 1),
    ("Exam Date: 05/01/2027 09:30 AM Venue: Main Hall Room 302", 1),
    ("AWB: 77120938102 Expected Delivery: Today 07:00 PM", 1),
    ("Monthly Rent Rs 16500 Security Deposit Rs 40000", 1),
    ("Effective Date 01/01/2027 Lock-in 6 Months", 1),
    ("Policy No 2918-4401-8821 Expiry Date 31/03/2027", 1),
    ("Account XXXX4912 Available Balance Rs 48250.50", 1),
    ("Network SSID: HomeFiber_5G Password: SkyBlue#8841", 1),
    ("Joining Date 15 Jan 2027 CTC Rs 850000 Bengaluru", 1),
    ("Check-in 14 Dec 2026 02:00 PM Check-out 16 Dec 2026 11:00 AM", 1),
    ("Booking ID OYO772910 Amount Paid Rs 1699", 1),
    ("Screen 3 Seat J12 J13 Showtime 07:30 PM", 1),
    ("Submit college project report before 6:00 PM", 1),
    ("Milk, Bread, Eggs, Butter, Coffee Beans", 1),
    ("Passport Renewal Appointment 29 Dec 11:30 AM PSK Mundhwa", 1),
    ("Warranty Valid Until 20 Nov 2028 Service Tag 8H9K2L1", 1),
    ("Hemoglobin 14.2 g/dL Fasting Blood Sugar 92 mg/dL", 1),

    # Noise / Boilerplate (0)
    ("Cancellation policy", 0),
    ("Your current cancellation charges according to the cancellation policy is highlighted below", 0),
    ("Cancellation time Cancellation charges", 0),
    ("Before 3rd Dec 07:00 PM Rs 540(90%)", 0),
    ("From 3rd Dec 07:00 PM Until 7th Dec 07:00 PM Rs 480(80%)", 0),
    ("Cancellation charges are computed on per seat basis.", 0),
    ("For Group bookings, cancellation of individual seats is allowed.", 0),
    ("Note: Cancellation charges mentioned above are excluding GST.", 0),
    ("How to cancel your ticket on redbus app", 0),
    ("Go to my bookings and choose the journey and cancel the ticket", 0),
    ("Need help? redBuddy is here for you!", 0),
    ("24x7 support Quick Resolution Multilingual", 0),
    ("CHAT WITH REDBUDDY", 0),
    ("Terms and conditions", 0),
    ("Hurray!! You have saved Rs. 30.00 and earned a cashback of Rs. 30.0 on this booking", 0),
    ("Cashback of Rs. 30.0 will be credited to your redBus wallet post journey", 0),
    ("Current redBus wallet balance Rs 306.5", 0),
    ("inclusive of GST", 0),
    ("Download our mobile app for exciting offers and discounts", 0),
    ("Please carry a valid government photo ID proof during travel", 0),
    ("This is a computer generated invoice and does not require signature", 0),
    ("Customer care toll free helpline 1800", 0),
    ("Adobe Identity UCS", 0),
    ("wkhtmltopdf 0.12.6 Qt 4.8.7", 0),
    ("Follow us on Instagram Facebook Twitter", 0),
    ("All disputes subject to local jurisdiction only", 0),
    ("Do not share your OTP or password with anyone", 0),
    ("Thank you for shopping with us! Visit again!", 0),
    ("Goods once sold will not be taken back or exchanged", 0),
    ("Save trees! Think before you print this email.", 0),
    ("This email and any attachments are confidential and intended solely for the recipient.", 0),
    ("Unsubscribe from promotional emails", 0),
    ("All rights reserved Privacy Policy", 0),
    ("Page 1 of 1", 0),
]

# Universal BIO-tagged sentences for open-domain NER
NER_SENTENCES = [
    ([("Flight", "O"), ("6E2041", "B-REF_ID"), ("DEL", "B-LOC"), ("to", "O"), ("BOM", "B-LOC"), ("08:15", "B-TIME"), ("Gate", "O"), ("24B", "B-SEAT_GATE"), ("Seat", "O"), ("12A", "B-SEAT_GATE")],),
    ([("Pune", "B-LOC"), ("to", "O"), ("Shirpur", "B-LOC"), ("10/12/2026", "B-DATE"), ("07:50", "B-TIME"), ("PM", "I-TIME"), ("PNR", "O"), ("124688", "B-REF_ID"), ("Rs.", "B-AMOUNT"), ("630.0", "I-AMOUNT")],),
    ([("Invoice", "O"), ("INV-3337", "B-REF_ID"), ("Due", "O"), ("Date", "O"), ("31/01/2016", "B-DATE"), ("Total", "O"), ("$93.50", "B-AMOUNT")],),
    ([("Coach", "O"), ("B4", "B-SEAT_GATE"), ("Seat", "O"), ("36", "I-SEAT_GATE"), ("PNR", "O"), ("4521890", "B-REF_ID"), ("17:00", "B-TIME")],),
    ([("Appointment", "O"), ("28/12/2026", "B-DATE"), ("10:30", "B-TIME"), ("AM", "I-TIME"), ("Token", "O"), ("19", "B-SEAT_GATE"), ("625mg", "B-AMOUNT")],),
    ([("Exam", "O"), ("05/01/2027", "B-DATE"), ("09:30", "B-TIME"), ("Roll", "O"), ("CS2026042", "B-REF_ID"), ("Room", "O"), ("302", "B-SEAT_GATE")],),
    ([("AWB", "O"), ("77120938102", "B-REF_ID"), ("Delivery", "O"), ("07:00", "B-TIME"), ("PM", "I-TIME"), ("Pune", "B-LOC")],),
    ([("Rent", "O"), ("Rs", "B-AMOUNT"), ("16500", "I-AMOUNT"), ("Effective", "O"), ("01/01/2027", "B-DATE"), ("Flat", "O"), ("402", "B-SEAT_GATE")],),
    ([("Meeting", "O"), ("11:30", "B-TIME"), ("AM", "I-TIME"), ("ID", "O"), ("84920194412", "B-REF_ID"), ("Passcode", "O"), ("928174", "B-REF_ID")],),
    ([("Balance", "O"), ("Rs", "B-AMOUNT"), ("48250.50", "I-AMOUNT"), ("Account", "O"), ("XXXX4912", "B-REF_ID"), ("23/12/2026", "B-DATE")],),
]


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


def train_and_save():
    texts = [t for t, _ in SALIENCE_SAMPLES]
    labels = [y for _, y in SALIENCE_SAMPLES]

    X_tr, X_te, y_tr, y_te = train_test_split(
        texts, labels, test_size=0.2, random_state=42, stratify=labels
    )

    eval_sal = Pipeline(
        [
            ("tfidf", TfidfVectorizer(ngram_range=(1, 2), sublinear_tf=True)),
            ("clf", LogisticRegression(C=2.0, class_weight="balanced", max_iter=1000)),
        ]
    )
    eval_sal.fit(X_tr, y_tr)
    preds = eval_sal.predict(X_te)
    print(
        f"Open Salience Test -> Accuracy: {accuracy_score(y_te, preds):.4f}, "
        f"F1: {f1_score(y_te, preds):.4f}"
    )

    # Fit final salience model on full corpus
    salience_classifier = Pipeline(
        [
            ("tfidf", TfidfVectorizer(ngram_range=(1, 2), sublinear_tf=True)),
            ("clf", LogisticRegression(C=2.0, class_weight="balanced", max_iter=1000)),
        ]
    )
    salience_classifier.fit(texts, labels)

    # Fit open-domain NER tagger
    ner_feats = []
    ner_labels = []
    for (sent,) in NER_SENTENCES:
        toks = [w for w, _ in sent]
        tags = [tag for _, tag in sent]
        ner_feats.extend(build_ner_features(toks))
        ner_labels.extend(tags)

    ner_vectorizer = DictVectorizer(sparse=True)
    X_ner = ner_vectorizer.fit_transform(ner_feats)
    ner_classifier = LogisticRegression(C=3.0, max_iter=1000)
    ner_classifier.fit(X_ner, ner_labels)

    bundle = {
        "mode": "open_domain_importance",
        "salience_classifier": salience_classifier,
        "ner_vectorizer": ner_vectorizer,
        "ner_classifier": ner_classifier,
    }
    joblib.dump(bundle, MODEL_PATH)
    print("Saved open-domain notee_cue_ml.pkl to:", MODEL_PATH)


if __name__ == "__main__":
    train_and_save()
