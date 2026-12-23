/**
 * Advanced Local Hybrid RAG Engine for Notee Cue:
 * 1. Sliding-window semantic chunking
 * 2. Hybrid Retrieval: BM25 + TF-IDF Cosine Similarity
 * 3. Multi-Query Expansion using an open-domain Knowledge Base
 * 4. Reciprocal Rank Fusion (RRF)
 * 5. Maximal Marginal Relevance (MMR) diversity reranking
 */

const STOP_WORDS = new Set([
  'the', 'is', 'at', 'which', 'on', 'and', 'a', 'an', 'of', 'for', 'in',
  'with', 'by', 'this', 'that', 'are', 'was', 'be', 'or', 'as', 'it', 'your',
  'you', 'we', 'our', 'will', 'please', 'have', 'has', 'had', 'from', 'to',
]);

// Domain Knowledge Base for Multi-Query Expansion across world topics
const DOMAIN_KNOWLEDGE_BASE = [
  {
    topic: 'travel_transit',
    triggers: /\b(flight|train|bus|boarding|pnr|coach|berth|gate|terminal|airline|irctc|redbus|railway|airport)\b/i,
    query: 'route destination departure time date gate seat coach platform pnr booking reference fare',
  },
  {
    topic: 'finance_billing',
    triggers: /\b(invoice|receipt|bill|tax|gst|payment|bank|statement|balance|credit|debit|emi|upi|account)\b/i,
    query: 'total amount payable due date invoice bill account number balance minimum payment vendor',
  },
  {
    topic: 'medical_health',
    triggers: /\b(prescription|rx|doctor|dr\.|clinic|hospital|patient|diagnosis|tablet|mg|ml|lab|report|blood|opd)\b/i,
    query: 'patient doctor diagnosis medicine dosage mg tablet follow up appointment date time token',
  },
  {
    topic: 'legal_contract',
    triggers: /\b(agreement|contract|lease|tenant|landlord|clause|party|witness|arbitration|notice|warranty|policy)\b/i,
    query: 'party effective date expiry term rent deposit penalty notice period policy number coverage',
  },
  {
    topic: 'academic_exam',
    triggers: /\b(exam|admit|hall\s*ticket|university|college|roll|semester|marks|grade|syllabus|assignment|lecture)\b/i,
    query: 'exam date time venue room roll number subject deadline submission score',
  },
  {
    topic: 'logistics_shipping',
    triggers: /\b(tracking|waybill|courier|parcel|shipment|dispatched|delivery|awb|fedex|dhl|bluedart|delhivery)\b/i,
    query: 'tracking number awb order id expected delivery date time address status',
  },
  {
    topic: 'work_hr_meeting',
    triggers: /\b(meeting|zoom|meet|teams|interview|offer|salary|ctc|joining|resume|memo|deadline|sprint)\b/i,
    query: 'meeting time date link id passcode room joining date role salary deadline action items',
  },
  {
    topic: 'tech_credentials',
    triggers: /\b(wifi|wi-fi|ssid|password|api|token|server|ssh|port|ip|pin|otp|key)\b/i,
    query: 'ssid network username password key pin port host url token',
  },
];

const UNIVERSAL_IMPORTANCE_QUERY =
  'urgent date time deadline total amount due reference id number code address location venue action';

function tokenize(text) {
  return String(text || '')
    .toLowerCase()
    .replace(/[^a-z0-9:/.-]+/g, ' ')
    .split(/\s+/)
    .filter((w) => w.length > 1 && !STOP_WORDS.has(w));
}

/**
 * Splits lines into overlapping semantic chunks (single lines + 2-line pairs)
 * so split table labels ("PNR\n124688") and standalone facts are both indexed.
 */
export function buildChunks(lines) {
  const chunks = [];
  for (let i = 0; i < lines.length; i++) {
    chunks.push({
      id: `L${i}`,
      text: lines[i],
      lineIndex: i,
      tokens: tokenize(lines[i]),
    });
    if (i + 1 < lines.length && lines[i].length < 60 && lines[i + 1].length < 60) {
      const merged = `${lines[i]} | ${lines[i + 1]}`;
      chunks.push({
        id: `W${i}`,
        text: merged,
        lineIndex: i,
        tokens: tokenize(merged),
      });
    }
  }
  return chunks;
}

function computeBm25Scores(chunks, queryTokens, k1 = 1.5, b = 0.75) {
  const N = chunks.length;
  if (N === 0) return new Map();

  const avgdl = chunks.reduce((sum, c) => sum + c.tokens.length, 0) / N || 1;
  const df = new Map();
  for (const c of chunks) {
    const uniq = new Set(c.tokens);
    for (const t of uniq) df.set(t, (df.get(t) || 0) + 1);
  }

  const scores = new Map();
  for (const c of chunks) {
    const tfMap = new Map();
    for (const t of c.tokens) tfMap.set(t, (tfMap.get(t) || 0) + 1);
    const dl = c.tokens.length || 1;

    let score = 0;
    for (const qt of queryTokens) {
      const tf = tfMap.get(qt) || 0;
      if (tf === 0) continue;
      const nq = df.get(qt) || 0;
      const idf = Math.log((N - nq + 0.5) / (nq + 0.5) + 1);
      const num = tf * (k1 + 1);
      const den = tf + k1 * (1 - b + (b * dl) / avgdl);
      score += idf * (num / den);
    }
    scores.set(c.id, score);
  }
  return scores;
}

function computeTfIdfCosineScores(chunks, queryTokens) {
  const N = chunks.length;
  if (N === 0) return new Map();

  const df = new Map();
  for (const c of chunks) {
    for (const t of new Set(c.tokens)) {
      df.set(t, (df.get(t) || 0) + 1);
    }
  }

  const idf = (t) => Math.log((N + 1) / ((df.get(t) || 0) + 1)) + 1;

  const qVec = new Map();
  for (const t of queryTokens) {
    qVec.set(t, (qVec.get(t) || 0) + idf(t));
  }
  const qNorm = Math.sqrt(Array.from(qVec.values()).reduce((s, v) => s + v * v, 0)) || 1;

  const scores = new Map();
  for (const c of chunks) {
    const cVec = new Map();
    for (const t of c.tokens) {
      cVec.set(t, (cVec.get(t) || 0) + idf(t));
    }
    const cNorm = Math.sqrt(Array.from(cVec.values()).reduce((s, v) => s + v * v, 0)) || 1;

    let dot = 0;
    for (const [t, qv] of qVec) {
      const cv = cVec.get(t);
      if (cv) dot += qv * cv;
    }
    scores.set(c.id, dot / (qNorm * cNorm));
  }
  return scores;
}

function jaccardSimilarity(tokensA, tokensB) {
  const a = new Set(tokensA);
  const b = new Set(tokensB);
  if (a.size === 0 || b.size === 0) return 0;
  let inter = 0;
  for (const t of a) if (b.has(t)) inter++;
  return inter / (a.size + b.size - inter);
}

/**
 * Runs Multi-Query Hybrid RAG (BM25 + TF-IDF Cosine + ML Salience + RRF + MMR)
 * and returns the top diverse, high-signal chunks.
 */
export function retrieveImportantContext({
  lines,
  fullText,
  salienceClassifier,
  topK = 6,
}) {
  const chunks = buildChunks(lines);
  if (chunks.length === 0) return { chunks: [], matchedTopics: [] };

  // Multi-Query Expansion from Knowledge Base
  const expandedQueries = [UNIVERSAL_IMPORTANCE_QUERY];
  const matchedTopics = [];
  for (const entry of DOMAIN_KNOWLEDGE_BASE) {
    if (entry.triggers.test(fullText)) {
      expandedQueries.push(entry.query);
      matchedTopics.push(entry.topic);
    }
  }
  const combinedQueryTokens = tokenize(expandedQueries.join(' '));

  // Score with BM25, TF-IDF Cosine, and ML Salience
  const bm25 = computeBm25Scores(chunks, combinedQueryTokens);
  const cosine = computeTfIdfCosineScores(chunks, combinedQueryTokens);

  const mlScores = new Map();
  for (const c of chunks) {
    const pred = salienceClassifier.predict(c.text);
    let s = pred.scores.salient ?? 0.5;
    if (/\d/.test(c.text)) s += 0.12;
    if (/^[A-Za-z][A-Za-z0-9\s/.-]{2,24}:\s*\S+/.test(c.text)) s += 0.15;
    if (/\b(?:[01]?\d|2[0-3]):[0-5]\d\b/.test(c.text)) s += 0.15;
    mlScores.set(c.id, s);
  }

  // Rank lists for Reciprocal Rank Fusion (RRF, k = 60)
  const rankBy = (scoreMap) => {
    const sorted = [...chunks].sort((a, b) => (scoreMap.get(b.id) || 0) - (scoreMap.get(a.id) || 0));
    const ranks = new Map();
    sorted.forEach((c, idx) => ranks.set(c.id, idx + 1));
    return ranks;
  };

  const rBm25 = rankBy(bm25);
  const rCos = rankBy(cosine);
  const rMl = rankBy(mlScores);

  const rrfScores = new Map();
  for (const c of chunks) {
    const rrf =
      1 / (60 + rBm25.get(c.id)) +
      1 / (60 + rCos.get(c.id)) +
      1.2 / (60 + rMl.get(c.id));
    rrfScores.set(c.id, rrf);
  }

  // Maximal Marginal Relevance (MMR, lambda = 0.72) for non-redundant selection
  const lambda = 0.72;
  const selected = [];
  const remaining = [...chunks];

  while (selected.length < topK && remaining.length > 0) {
    let bestIdx = 0;
    let bestMmr = -Infinity;

    for (let i = 0; i < remaining.length; i++) {
      const cand = remaining[i];
      const rel = rrfScores.get(cand.id) || 0;
      let maxSim = 0;
      for (const sel of selected) {
        const sim = jaccardSimilarity(cand.tokens, sel.tokens);
        if (sim > maxSim) maxSim = sim;
      }
      const mmr = lambda * rel - (1 - lambda) * maxSim;
      if (mmr > bestMmr) {
        bestMmr = mmr;
        bestIdx = i;
      }
    }

    const chosen = remaining.splice(bestIdx, 1)[0];
    selected.push({
      id: chosen.id,
      text: chosen.text,
      lineIndex: chosen.lineIndex,
      score: Number((rrfScores.get(chosen.id) || 0).toFixed(4)),
    });
  }

  return { chunks: selected, matchedTopics };
}
