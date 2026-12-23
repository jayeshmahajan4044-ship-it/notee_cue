import fs from 'node:fs';
import { NaiveBayesClassifier } from './classifier.js';
import { retrieveImportantContext } from './rag.js';
import { MODEL_PATH, trainModels } from './train.js';

let cachedModels = null;

function getModels() {
  if (cachedModels) return cachedModels;
  let bundle;
  if (fs.existsSync(MODEL_PATH)) {
    bundle = JSON.parse(fs.readFileSync(MODEL_PATH, 'utf8'));
  } else {
    bundle = trainModels();
  }
  cachedModels = {
    docClassifier: NaiveBayesClassifier.fromJSON(bundle.docClassifier),
    salienceClassifier: NaiveBayesClassifier.fromJSON(bundle.salienceClassifier),
    metrics: bundle.metrics,
  };
  return cachedModels;
}

const OLED_ABBREVIATIONS = [
  [/\bBOARDING\b/g, 'BRD'],
  [/\bDROPPING\b/g, 'DRP'],
  [/\bDEPARTURE\b/g, 'DEP'],
  [/\bDEPARTS\b/g, 'DEP'],
  [/\bARRIVAL\b/g, 'ARR'],
  [/\bPLATFORM\b/g, 'PF'],
  [/\bTERMINAL\b/g, 'T'],
  [/\bJUNCTION\b/g, 'JN'],
  [/\bSTATION\b/g, 'STN'],
  [/\bAIRPORT\b/g, 'APT'],
  [/\bBOOKING\b/g, 'BK'],
  [/\bCONFIRMATION\b/g, 'CONF'],
  [/\bINVOICE\b/g, 'INV'],
  [/\bRECEIPT\b/g, 'RCPT'],
  [/\bACCOUNT\b/g, 'ACC'],
  [/\bCONSUMER\b/g, 'CONS'],
  [/\bPASSWORD\b/g, 'PASS'],
  [/\bMEETING\b/g, 'MTG'],
  [/\bAPPOINTMENT\b/g, 'APPT'],
  [/\bPRESCRIPTION\b/g, 'RX'],
  [/\bTRACKING\b/g, 'TRK'],
  [/\bDELIVERY\b/g, 'DELIV'],
  [/\bINSURANCE\b/g, 'INS'],
  [/\bPOLICY\b/g, 'POL'],
  [/\bNUMBER\b/g, 'NO'],
  [/\bTICKET\b/g, 'TKT'],
  [/\bPASSENGER\b/g, 'PAX'],
  [/\bTRAVELS\b/g, 'TRV'],
  [/\bEXPRESS\b/g, 'EXP'],
  [/\bBYPASS\b/g, 'BYP'],
  [/\bCHECK-IN\b/g, 'IN'],
  [/\bCHECK-OUT\b/g, 'OUT'],
  [/\bRS\.?\s*/g, 'RS '],
  [/\bINR\s*/g, 'RS '],
  [/\s+TO\s+/g, '->'],
];

const FILLER_WORDS = new Set(['THE', 'AT', 'ON', 'IN', 'FOR', 'WITH', 'OF', 'AND', 'A', 'AN']);

/**
 * Intelligently shortens any string to 1..21 uppercase ASCII chars
 * for the 128x64 OLED display without scrolling.
 */
export function shortenForOled(input, maxLen = 21) {
  let s = String(input || '')
    .replace(/\|/g, ' ')
    .replace(/₹/g, 'RS ')
    .replace(/€/g, 'EUR ')
    .replace(/[^\x20-\x7E]/g, ' ')
    .toUpperCase()
    .replace(/\s+/g, ' ')
    .trim();

  if (!s) return 'CHECK NOTEE APP';
  if (s.length <= maxLen) return s;

  for (const [pattern, replacement] of OLED_ABBREVIATIONS) {
    s = s.replace(pattern, replacement).replace(/\s+/g, ' ').trim();
    if (s.length <= maxLen) return s;
  }

  const words = s.split(' ').filter((w) => !FILLER_WORDS.has(w) || /\d/.test(w));
  s = words.join(' ').trim();
  if (s.length <= maxLen) return s;

  s = s.replace(/\s*->\s*/g, '->').replace(/\s*:\s*/g, ':');
  if (s.length <= maxLen) return s;

  const cut = s.slice(0, maxLen);
  const lastSpace = cut.lastIndexOf(' ');
  if (lastSpace >= 10) {
    return cut.slice(0, lastSpace).trim();
  }
  return cut.trim();
}

const NOISE_LINE_RE =
  /\b(?:cancellation\s*policy|cancellation\s*charges|before\s+\d|from\s+\d.*until|inclusive\s+of\s+gst|excluding\s+gst|how\s+to\s+cancel|my\s+bookings|need\s+help|redbuddy|24x7\s+support|quick\s+resolution|multilingual|terms\s+and\s+conditions|cashback|wallet\s+balance|hurray|wkhtmltopdf|qt\s*\d|adobe\s+identity|computer\s+generated|photo\s+id\s+proof|follow\s+us|thank\s+you\s+for\s+shopping|goods\s+once\s+sold|think\s+before\s+you\s+print|unsubscribe|all\s+rights\s+reserved|privacy\s+policy|do\s+not\s+reply|confidential\s+and\s+intended)\b/i;

const MONTHS = '(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*';

function cleanRawLines(rawText) {
  return String(rawText || '')
    .split(/\r?\n/)
    .map((l) => l.replace(/\s+/g, ' ').trim())
    .filter((l) => l.length >= 2 && !/^[-_=|*•.]+$/.test(l) && !/^[\d\s+()-]{7,}$/.test(l));
}

/**
 * Open-domain line scorer combining:
 * 1. Trained ML salience classifier probability
 * 2. Key-Value / structured entity signals (dates, times, IDs, amounts, routes, credentials)
 * 3. Document-wide TF word centrality (TextRank-style importance)
 */
function rankLinesOpenDomain(lines, salienceClassifier) {
  if (lines.length === 0) return [];

  // Compute word frequencies across the document for centrality scoring
  const wordFreq = new Map();
  for (const line of lines) {
    const words = line.toLowerCase().match(/[a-z]{3,}/g) || [];
    for (const w of words) {
      wordFreq.set(w, (wordFreq.get(w) || 0) + 1);
    }
  }

  const scored = [];
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (NOISE_LINE_RE.test(line)) continue;

    const mlPred = salienceClassifier.predict(line);
    let score = (mlPred.scores.salient ?? 0.5) * 40;

    // Key-Value structure ("Label: Value")
    if (/^[A-Za-z][A-Za-z0-9\s/.-]{2,24}:\s*\S+/.test(line)) score += 22;

    // High-value universal entities
    if (/\b(?:[01]?\d|2[0-3]):[0-5]\d(?:\s?[ap]m)?\b/i.test(line)) score += 24;
    if (/\b\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?\b|\b\d{1,2}\s+(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b/i.test(line)) {
      score += 18;
    }
    if (/(?:rs\.?|inr|₹|\$|€)\s*\d+/i.test(line)) score += 16;
    if (/\b(?:pnr|id|no\.?|ref|code|tracking|order|invoice|bill|policy|token|roll|seat|gate|coach|room|pass|ssid|pin|otp)\b/i.test(line)) {
      score += 20;
    }
    if (/\b[A-Z]{2,}[0-9]{2,}\b|\b\d{5,}\b/.test(line)) score += 12;
    if (/\b[A-Za-z]{3,}\s*(?:->|-|to)\s*[A-Za-z]{3,}\b/i.test(line)) score += 18;
    if (/\b(?:meet\.google\.com|teams\.microsoft\.com|zoom\.us)\b/i.test(line)) score += 22;

    // Position bonus (header / top lines often hold the main subject/title)
    if (i < 3) score += 10;

    // Penalize overly long prose paragraphs or dropping/secondary dates
    if (line.length > 140) score -= 12;
    if (/\bdropping\b/i.test(line)) score -= 15;

    // Centrality bonus from repeated domain words
    const words = line.toLowerCase().match(/[a-z]{3,}/g) || [];
    let centrality = 0;
    for (const w of words) {
      const f = wordFreq.get(w) || 0;
      if (f >= 2 && f <= 12) centrality += 2;
    }
    score += Math.min(12, centrality);

    scored.push({ line, score, index: i });
  }

  scored.sort((a, b) => b.score - a.score);
  return scored;
}

function extractDateTime(lines, fullText) {
  const priorityRe =
    /\b(?:journey\s*date|departure|departs|boarding|check-?in|showtime|match\s*starts|due\s*date|due|effective|appointment|deadline|exam\s*date|date\s*and\s*time|delivery)\b/i;

  const parseDtFrom = (str) => {
    const timeM = str.match(/\b((?:[01]?\d|2[0-3]):[0-5]\d(?:\s?[AP]M)?)\b/i);
    const dateM =
      str.match(/\b(\d{1,2}[/-]\d{1,2}[/-]\d{2,4})\b/) ||
      str.match(/\b([1-9]|[12]\d|3[01])[/-](1[0-2]|0?[1-9])\b(?![/-]\d)/) ||
      str.match(new RegExp(`\\b(\\d{1,2}\\s+${MONTHS}(?:\\s+\\d{2,4})?)\\b`, 'i')) ||
      str.match(new RegExp(`\\b(${MONTHS}\\s+\\d{1,2},?\\s+\\d{4})\\b`, 'i'));
    return {
      date: dateM ? dateM[1].toUpperCase() : '',
      time: timeM ? timeM[1].toUpperCase().replace(/\s+/, ' ') : '',
    };
  };

  for (let i = 0; i < lines.length; i++) {
    if (priorityRe.test(lines[i]) && !/\bdropping\b/i.test(lines[i])) {
      const windowText = [lines[i], lines[i + 1] || ''].join(' ');
      const dt = parseDtFrom(windowText);
      if (dt.time || dt.date) return dt;
    }
  }

  for (const line of lines) {
    if (/\bdropping\b/i.test(line)) continue;
    const dt = parseDtFrom(line);
    if (dt.time || dt.date) return dt;
  }

  return parseDtFrom(fullText);
}

function normalizeIsoDateAndTime(dt) {
  let dueDate = null;
  let dueTime = null;

  if (dt.date) {
    const slash = dt.date.match(/^(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})$/);
    if (slash) {
      const d = slash[1].padStart(2, '0');
      const m = slash[2].padStart(2, '0');
      const y = slash[3].length === 2 ? `20${slash[3]}` : slash[3];
      dueDate = `${y}-${m}-${d}`;
    }
  }
  if (dt.time) {
    const tm = dt.time.match(/^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$/i);
    if (tm) {
      let hh = Number.parseInt(tm[1], 10);
      const mm = tm[2];
      const ap = tm[3]?.toUpperCase();
      if (ap === 'PM' && hh < 12) hh += 12;
      if (ap === 'AM' && hh === 12) hh = 0;
      dueTime = `${String(hh).padStart(2, '0')}:${mm}`;
    }
  }
  return { dueDate, dueTime };
}

function inferOpenCategory(text, docPred, filename) {
  // If trained classifier is confident, use it; otherwise infer openly from document header/filename
  if (docPred.confidence >= 0.55) {
    return docPred.label;
  }
  const combined = `${filename} ${text.slice(0, 600)}`.toLowerCase();
  if (/\b(rx|prescription|mg\b|tablet|capsule|dosage|clinic|hospital|diagnosis)\b/.test(combined)) {
    return 'medical';
  }
  if (/\b(admit\s*card|exam|hall\s*ticket|roll\s*no|semester|timetable|syllabus)\b/.test(combined)) {
    return 'academic';
  }
  if (/\b(tracking|waybill|shipped|courier|dispatched|parcel|delivery)\b/.test(combined)) {
    return 'shipping';
  }
  if (/\b(policy|insurance|premium|sum\s*assured|nominee|warranty)\b/.test(combined)) {
    return 'policy';
  }
  if (/\b(resume|curriculum\s*vitae|experience|skills|education)\b/.test(combined)) {
    return 'resume';
  }
  return docPred.label || 'document';
}

/**
 * Extracts compact, high-signal facts from ANY document without limiting to fixed categories.
 */
function extractUniversalHighlights(lines, ranked, fullText) {
  const highlights = [];
  const cardCandidates = [];

  // 1. Route / Origin-Destination if clearly present
  const routeM =
    fullText.match(/\b([A-Z][a-zA-Z]{2,14})\s*(?:->|-|to)\s*([A-Z][a-zA-Z]{2,14})(?=\s+on\b|\s*,|\s*$|\s+\d)/) ||
    fullText.match(/\b([A-Z]{3})\s*(?:->|-|TO)\s*([A-Z]{3})\b/);
  if (
    routeM &&
    !/^(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|mon|tue|wed|thu|fri|sat|sun|ac|non|net|tax)$/i.test(routeM[1])
  ) {
    const route = `${routeM[1]} -> ${routeM[2]}`;
    highlights.push(`Route: ${route}`);
    cardCandidates.push(shortenForOled(route));
  }

  // 2. Primary Date & Time
  const dt = extractDateTime(lines, fullText);
  if (dt.date || dt.time) {
    const dtStr = [dt.date, dt.time].filter(Boolean).join(' ');
    highlights.push(`Date/Time: ${dtStr}`);
    const compactDt = [
      dt.date ? dt.date.replace(/\/\d{4}$/, '') : '',
      dt.time ? dt.time.replace(/\s+(AM|PM)$/, '$1') : '',
    ]
      .filter(Boolean)
      .join(' ');
    cardCandidates.push(shortenForOled(compactDt));
  }

  // 3. Key-Value pairs & universal identifiers (PNR, Invoice, Tracking, Seat, SSID, Token, Amount)
  const kvPatterns = [
    { label: 'Ref', re: /\b(?:PNR\s*(?:No\.?)?|Ticket\s*(?:No|Number)|Invoice\s*(?:No\.?|Number|#)|Tracking\s*(?:ID|No)|Order\s*(?:ID|No|#)|Booking\s*(?:ID|Ref|PIN)|Policy\s*(?:No\.?|#)|Roll\s*(?:No\.?)|Consumer\s*(?:No\.?)|Account\s*(?:ID|No\.?))\s*[:#-]?\s*([A-Z0-9-]{4,18})\b/i },
    { label: 'Seat/Gate', re: /\b(Coach\s*[A-Z0-9]{1,4}\s*(?:Seat|Berth)\s*[A-Z0-9]{1,4}|(?:Seat|Gate|Platform|Room|Screen|Token)\s*(?:No\.?)?\s*[:#-]?\s*[A-Z0-9]{1,6})\b/i },
    { label: 'Wi-Fi', re: /\b(?:(?:Network\s+)?SSID|Network)\s*[:#-]?\s*([A-Za-z0-9_.-]{3,24})/i },
    { label: 'Pass', re: /\b(?:Password|Pass\s*Key|Passcode|PIN|Pass)\s*[:#-]\s*(\S{4,24})/i },
    { label: 'Amount', re: /\b(?:Grand\s*Total|Total\s*(?:Amount|Due|Payable|Paid)?|Net\s*Payable|Amount\s*(?:Due|Payable)?|Fare|Price)\s*[:#-]?\s*((?:Rs\.?|INR|₹|\$|€)\s*[0-9,]+(?:\.\d{1,2})?)/i },
  ];

  for (const { label, re } of kvPatterns) {
    const m = fullText.match(re);
    if (m && m[1]) {
      const val = m[1].trim();
      if (label === 'Seat/Gate' && /\b(?:no|is|on|basis|allowed)\b$/i.test(val)) continue;
      const entry = `${label}: ${val}`;
      if (!highlights.some((h) => h.includes(val))) {
        highlights.push(entry);
      }
      cardCandidates.push(shortenForOled(label === 'Amount' || label === 'Seat/Gate' ? val : `${label.toUpperCase()} ${val}`));
    }
  }

  // 4. Fill remaining summary & cards from top ML-ranked salient lines (open-domain!)
  for (const item of ranked) {
    if (highlights.length >= 6 && cardCandidates.length >= 3) break;
    const clean = item.line;
    if (highlights.length < 6 && !highlights.some((h) => h.toLowerCase().includes(clean.toLowerCase().slice(0, 18)))) {
      highlights.push(clean);
    }
    if (cardCandidates.length < 5) {
      cardCandidates.push(shortenForOled(clean));
    }
  }

  return { dt, highlights, cardCandidates };
}

export function extractDocumentFeatures({ text, filename = '' }) {
  const { docClassifier, salienceClassifier } = getModels();
  const lines = cleanRawLines(text);
  const cleanText = lines.join('\n');

  const docPred = docClassifier.predict(String(text || '').slice(0, 4000) || cleanText);
  const category = inferOpenCategory(cleanText, docPred, filename);
  const ranked = rankLinesOpenDomain(lines, salienceClassifier);

  // Advanced Hybrid RAG (BM25 + TF-IDF Cosine + ML Salience + RRF + MMR)
  const ragResult = retrieveImportantContext({
    lines: lines.filter((l) => !NOISE_LINE_RE.test(l)),
    fullText: cleanText || text,
    salienceClassifier,
    topK: 6,
  });

  const { dt, highlights, cardCandidates } = extractUniversalHighlights(lines, ranked, cleanText || text);

  // Inject top MMR-reranked RAG chunks if they add unique high-value context
  for (const chunk of ragResult.chunks) {
    const cleanChunk = chunk.text.replace(/\s*\|\s*/g, ' - ').trim();
    if (
      highlights.length < 6 &&
      !highlights.some((h) => h.toLowerCase().includes(cleanChunk.toLowerCase().slice(0, 18)))
    ) {
      highlights.push(cleanChunk);
    }
    if (cardCandidates.length < 6) {
      cardCandidates.push(shortenForOled(cleanChunk));
    }
  }

  // Pick a clean, human-readable title from top header/ranked line or filename
  const headerCandidate = lines.find((l) => l.length >= 4 && l.length <= 52 && !/^\d+$/.test(l));
  const title = headerCandidate || (filename ? filename.replace(/\.[^.]+$/, '') : 'Document');

  const summaryNotes = highlights.slice(0, 6).join('\n');

  const glanceCards = [];
  for (const c of cardCandidates) {
    if (c && !glanceCards.includes(c)) glanceCards.push(c);
    if (glanceCards.length === 3) break;
  }
  const fallbacks = [shortenForOled(title), shortenForOled(lines[0] || filename || 'TASK READY'), 'CHECK NOTEE APP'];
  for (const fb of fallbacks) {
    if (glanceCards.length === 3) break;
    if (fb && !glanceCards.includes(fb)) glanceCards.push(fb);
  }
  while (glanceCards.length < 3) glanceCards.push('CHECK NOTEE APP');

  const { dueDate, dueTime } = normalizeIsoDateAndTime(dt);
  const isUrgent = Boolean(dueDate || dueTime || /\b(urgent|due|boarding|departure|deadline|exam|appointment)\b/i.test(cleanText));
  const priority = isUrgent ? 'high' : 'medium';

  return {
    category,
    confidence: Number(docPred.confidence.toFixed(3)),
    title,
    summaryNotes,
    glanceCards,
    details: {
      date: dt.date || null,
      time: dt.time || null,
      topHighlights: highlights.slice(0, 4),
      ragTopics: ragResult.matchedTopics,
      ragChunks: ragResult.chunks.slice(0, 3),
    },
    dueDate,
    dueTime,
    priority,
    modelSource: 'local_ml_rag',
  };
}
