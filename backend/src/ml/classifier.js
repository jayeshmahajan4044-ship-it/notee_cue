/**
 * Lightweight Multinomial Naive Bayes + Structural Feature Tokenizer
 * Runs 100% locally in Node.js with zero external API calls.
 */

const STOP_WORDS = new Set([
  'the', 'is', 'at', 'which', 'on', 'and', 'a', 'an', 'of', 'for', 'in',
  'with', 'by', 'this', 'that', 'are', 'was', 'be', 'or', 'as', 'it', 'your',
  'you', 'we', 'our', 'will', 'please', 'have', 'has', 'had', 'from',
]);

export function tokenizeWithFeatures(text, { useCharNgrams = true } = {}) {
  const raw = String(text || '');
  const lower = raw.toLowerCase();
  const words = lower
    .replace(/[^a-z0-9:/.-]+/g, ' ')
    .split(/\s+/)
    .filter((w) => w.length > 1 && !STOP_WORDS.has(w));

  const tokens = [...words];

  // Add word bigrams for stronger phrase discrimination
  for (let i = 0; i < words.length - 1; i++) {
    tokens.push(`${words[i]}_${words[i + 1]}`);
  }

  // Add character 4-grams for morphological generalization on unseen words
  if (useCharNgrams) {
    for (const w of words) {
      if (w.length >= 5 && !/^\d+$/.test(w)) {
        for (let i = 0; i <= w.length - 4; i++) {
          tokens.push(`c4_${w.slice(i, i + 4)}`);
        }
      }
    }
  }

  // Structural meta-features (generalizes across unseen numbers/names)
  if (/\b(?:[01]?\d|2[0-3]):[0-5]\d(?:\s?[ap]m)?\b/i.test(raw)) {
    tokens.push('__META_TIME__');
  }
  if (/\b\d{1,2}[/-]\d{1,2}[/-]\d{2,4}\b|\b\d{1,2}\s+(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b/i.test(raw)) {
    tokens.push('__META_DATE__');
  }
  if (/(?:rs\.?|inr|₹|\$|€)\s?\d+/i.test(raw)) {
    tokens.push('__META_PRICE__');
  }
  if (/\bpnr\b|\bticket\s*(?:no|number)\b|\bbooking\s*(?:id|ref|pin)\b|\bconfirmation\b/i.test(raw)) {
    tokens.push('__META_PNR__');
  }
  if (/\bseat\b|\bcoach\b|\bberth\b|\bgate\b|\bplatform\b|\bterminal\b/i.test(raw)) {
    tokens.push('__META_SEAT_GATE__');
  }
  if (/\b[a-z]{3,}\s*(?:->|-|to)\s*[a-z]{3,}\b/i.test(raw)) {
    tokens.push('__META_ROUTE__');
  }
  if (/\b(?:6e|ai|uk|ek|dl|qp|fr|lh|ba|qr)\s?-?\s?\d{2,4}\b/i.test(raw)) {
    tokens.push('__META_FLIGHT_CODE__');
  }
  if (/\b\d{5}\b/.test(raw) && /\b(?:train|express|rajdhani|shatabdi|irctc|coach|berth)\b/i.test(raw)) {
    tokens.push('__META_TRAIN_NO__');
  }
  if (/\b(?:tax\s*invoice|purchase\s*order|proforma|commercial\s*invoice|gstin|subtotal|bill\s*to|invoice\s*(?:no|number|#))\b/i.test(raw)) {
    tokens.push('__META_INVOICE__');
  }
  if (/\b(?:pos\s*receipt|cash\s*memo|grand\s*total|net\s*payable|paid\s*via|qty|supermarket|mart|pharmacy|store\s*#)\b/i.test(raw)) {
    tokens.push('__META_RECEIPT__');
  }
  if (/\b(?:electricity\s*bill|broadband|postpaid|credit\s*card|consumer\s*no|piped\s*gas|maintenance\s*bill|due\s*date)\b/i.test(raw)) {
    tokens.push('__META_BILL__');
  }
  if (/\b(?:google\s*meet|zoom|microsoft\s*teams|meeting\s*id|passcode|standup|appointment|doctor|opd|token)\b/i.test(raw)) {
    tokens.push('__META_MEETING__');
  }
  if (/\b(?:shopping\s*list|checklist|groceries|supermarket\s*items|packing\s*checklist|buy\s+)\b/i.test(raw)) {
    tokens.push('__META_SHOPPING__');
  }
  if (/\b(?:check-?in|check-?out|hotel|resort|hostel|deluxe\s*room|king\s*room)\b/i.test(raw)) {
    tokens.push('__META_HOTEL__');
  }
  if (/\b(?:bookmyshow|ticketmaster|showtime|screen\s*\d|audi\s*\d|stadium|concert|festival|wristband)\b/i.test(raw)) {
    tokens.push('__META_EVENT__');
  }
  if (/\b(?:prescription|clinic|hospital|patient|diagnosis|hemoglobin|blood|tablet|mg\b|ml\b|dental|optometry|discharge|vaccination)\b/i.test(raw)) {
    tokens.push('__META_MEDICAL__');
  }
  if (/\b(?:agreement|nda|landlord|tenant|offer\s*letter|ctc|insurance|policy\s*(?:no|#)|warranty|service\s*tag|jurisdiction|governing\s*law)\b/i.test(raw)) {
    tokens.push('__META_LEGAL__');
  }
  if (/\b(?:admit\s*card|hall\s*ticket|roll\s*no|semester|university|college|exam|gate\s*20\d\d|ielts|nptel|viva|assignment|moodle)\b/i.test(raw)) {
    tokens.push('__META_ACADEMIC__');
  }
  if (/\b(?:awb|tracking\s*(?:id|no)?|shipment|courier|dispatched|out\s*for\s*delivery|bluedart|delhivery|fedex|speed\s*post|arriving)\b/i.test(raw)) {
    tokens.push('__META_SHIPPING__');
  }
  if (/\b(?:savings\s*account|fixed\s*deposit|utr|neft|imps|rtgs|folio|sip|mutual\s*fund|itr|loan\s*emi|available\s*balance)\b/i.test(raw)) {
    tokens.push('__META_BANKING__');
  }
  if (/\b(?:memo|resume|cv|wi-?fi|ssid|pass\s*key|service\s*reminder|passport|locker)\b/i.test(raw)) {
    tokens.push('__META_GENERAL__');
  }
  if (/\bcancel|cancellation|refund|cashback|wallet|terms|conditions|gst|helpline|support|redbuddy|wkhtmltopdf|adobe|do\s+not\s+share|thank\s+you\s+for|visit\s+again|unsubscribe|jurisdiction\b/i.test(raw)) {
    tokens.push('__META_NOISE_KW__');
  }

  return tokens;
}

export class NaiveBayesClassifier {
  constructor(alpha = 0.5, { useCharNgrams = true } = {}) {
    this.alpha = alpha;
    this.useCharNgrams = useCharNgrams;
    this.classCounts = {};
    this.tokenCounts = {};
    this.totalTokensPerClass = {};
    this.vocab = new Set();
    this.totalDocs = 0;
  }

  train(samples) {
    this.classCounts = {};
    this.tokenCounts = {};
    this.totalTokensPerClass = {};
    this.vocab = new Set();
    this.totalDocs = samples.length;

    for (const { label, text } of samples) {
      this.classCounts[label] = (this.classCounts[label] || 0) + 1;
      if (!this.tokenCounts[label]) {
        this.tokenCounts[label] = {};
        this.totalTokensPerClass[label] = 0;
      }
      const tokens = tokenizeWithFeatures(text, { useCharNgrams: this.useCharNgrams });
      for (const tok of tokens) {
        this.vocab.add(tok);
        this.tokenCounts[label][tok] = (this.tokenCounts[label][tok] || 0) + 1;
        this.totalTokensPerClass[label] += 1;
      }
    }
  }

  predict(text) {
    const tokens = tokenizeWithFeatures(text, { useCharNgrams: this.useCharNgrams });
    const vocabSize = Math.max(1, this.vocab.size);
    const classes = Object.keys(this.classCounts);
    if (classes.length === 0) {
      return { label: 'general', confidence: 0, scores: {} };
    }

    const logProbs = {};
    let maxLog = -Infinity;

    for (const cls of classes) {
      // Uniform class prior prevents sample-count imbalance bias
      let logP = 0;
      const denom = this.totalTokensPerClass[cls] + this.alpha * vocabSize;
      const counts = this.tokenCounts[cls];

      for (const tok of tokens) {
        if (!this.vocab.has(tok)) continue;
        const count = counts[tok] || 0;
        logP += Math.log((count + this.alpha) / denom);
      }
      logProbs[cls] = logP;
      if (logP > maxLog) maxLog = logP;
    }

    // Softmax over log probabilities for calibrated confidence
    let sumExp = 0;
    const scores = {};
    for (const cls of classes) {
      const e = Math.exp(logProbs[cls] - maxLog);
      scores[cls] = e;
      sumExp += e;
    }

    let bestLabel = classes[0];
    let bestScore = -1;
    for (const cls of classes) {
      scores[cls] = scores[cls] / sumExp;
      if (scores[cls] > bestScore) {
        bestScore = scores[cls];
        bestLabel = cls;
      }
    }

    return { label: bestLabel, confidence: bestScore, scores };
  }

  toJSON() {
    return {
      alpha: this.alpha,
      useCharNgrams: this.useCharNgrams,
      classCounts: this.classCounts,
      tokenCounts: this.tokenCounts,
      totalTokensPerClass: this.totalTokensPerClass,
      vocab: Array.from(this.vocab),
      totalDocs: this.totalDocs,
    };
  }

  static fromJSON(data) {
    const clf = new NaiveBayesClassifier(data.alpha ?? 0.5, {
      useCharNgrams: data.useCharNgrams ?? true,
    });
    clf.classCounts = data.classCounts || {};
    clf.tokenCounts = data.tokenCounts || {};
    clf.totalTokensPerClass = data.totalTokensPerClass || {};
    clf.vocab = new Set(data.vocab || []);
    clf.totalDocs = data.totalDocs || 0;
    return clf;
  }
}
