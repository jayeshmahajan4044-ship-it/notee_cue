import fs from 'node:fs';
import { NaiveBayesClassifier } from './classifier.js';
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

  // Drop filler words while preserving numbers/codes
  const words = s.split(' ').filter((w) => !FILLER_WORDS.has(w) || /\d/.test(w));
  s = words.join(' ').trim();
  if (s.length <= maxLen) return s;

  // Compact spaces around arrows/colons
  s = s.replace(/\s*->\s*/g, '->').replace(/\s*:\s*/g, ':');
  if (s.length <= maxLen) return s;

  // Trim at word boundary if possible
  const cut = s.slice(0, maxLen);
  const lastSpace = cut.lastIndexOf(' ');
  if (lastSpace >= 10) {
    return cut.slice(0, lastSpace).trim();
  }
  return cut.trim();
}

const NOISE_LINE_RE =
  /\b(?:cancellation\s*policy|cancellation\s*charges|before\s+\d|from\s+\d.*until|inclusive\s+of\s+gst|excluding\s+gst|how\s+to\s+cancel|my\s+bookings|need\s+help|redbuddy|24x7\s+support|quick\s+resolution|multilingual|terms\s+and\s+conditions|cashback|wallet\s+balance|hurray|wkhtmltopdf|qt\s*\d|adobe\s+identity|computer\s+generated|photo\s+id\s+proof|follow\s+us)\b/i;

function filterSalientLines(rawText, salienceClassifier) {
  const lines = String(rawText || '')
    .split(/\r?\n/)
    .map((l) => l.replace(/\s+/g, ' ').trim())
    .filter((l) => l.length >= 2 && !/^[-_=|*•]+$/.test(l));

  const kept = [];
  for (const line of lines) {
    if (NOISE_LINE_RE.test(line)) continue;
    const pred = salienceClassifier.predict(line);
    // Keep if predicted salient, OR if it contains strong travel/schedule/money signals
    const hasStrongEntity =
      /\b(?:pnr|seat|coach|berth|gate|terminal|platform|boarding|dropping|journey|departure|check-?in|screen|meeting|due)\b/i.test(
        line
      ) || /\b(?:[01]?\d|2[0-3]):[0-5]\d\b/.test(line);

    if (pred.label === 'salient' || pred.scores.salient >= 0.42 || hasStrongEntity) {
      kept.push(line);
    }
  }
  return kept.length > 0 ? kept : lines.slice(0, 12);
}

const MONTHS = '(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*';

function extractRoute(text) {
  // e.g. "Pune-Shirpur on Thursday" or "Pune to Shirpur" or "DEL to BOM"
  const m1 = text.match(
    /\b([A-Z][a-zA-Z]{2,14})\s*(?:->|-|to)\s*([A-Z][a-zA-Z]{2,14})(?=\s+on\b|\s*,|\s*$|\s+\d)/
  );
  if (m1) {
    const a = m1[1].trim();
    const b = m1[2].trim();
    if (!/^(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|mon|tue|wed|thu|fri|sat|sun|ac|non)$/i.test(a) &&
        !/^(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|mon|tue|wed|thu|fri|sat|sun|ac|non)$/i.test(b)) {
      return `${a} -> ${b}`;
    }
  }
  const m2 = text.match(/\b([A-Z]{3})\s*(?:->|-|TO)\s*([A-Z]{3})\b/);
  if (m2) return `${m2[1]} -> ${m2[2]}`;

  const fromTo = text.match(/\bFrom\s+([A-Za-z ]{3,18}?)\s+To\s+([A-Za-z ]{3,18}?)(?=\s+(?:Dep|Train|Flight|Bus|PNR|Date|\d|$))/i);
  if (fromTo) return `${fromTo[1].trim()} -> ${fromTo[2].trim()}`;

  return '';
}

function extractSeatOrGate(text, lines) {
  // Flight / Train / Bus seat, coach, gate
  const coachSeat = text.match(/\bCoach\s*[:#-]?\s*([A-Z0-9]{1,4})\b.*?\b(?:Seat|Berth)\s*(?:no\.?)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b/i);
  if (coachSeat) return `COACH ${coachSeat[1].toUpperCase()} SEAT ${coachSeat[2].toUpperCase()}`;

  const gateSeat = text.match(/\bGate\s*[:#-]?\s*([A-Z0-9]{1,4})\b.*?\bSeat\s*(?:no\.?)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b/i);
  if (gateSeat) return `GATE ${gateSeat[1].toUpperCase()} SEAT ${gateSeat[2].toUpperCase()}`;

  const seatDirect = text.match(/\bSeat\s*(?:no\.?|number)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b/i);
  if (seatDirect && !/^(?:NO|IS|ON|BASIS|ALLOWED)$/i.test(seatDirect[1])) {
    return `SEAT ${seatDirect[1].toUpperCase()}`;
  }

  // Table layout like redBus: "Passenger Details Seat no" followed by "Jayesh" "21Yrs, MALE" "C"
  for (let i = 0; i < lines.length; i++) {
    if (/\bseat\s*no\b/i.test(lines[i])) {
      for (let j = i; j <= Math.min(i + 4, lines.length - 1); j++) {
        const loneSeat = lines[j].match(/\b([A-Z]\d{0,2}|\d{1,2}[A-Z]?)\s*$/);
        if (loneSeat && !/^(?:MALE|FEMALE|YRS|AGE)$/i.test(loneSeat[1])) {
          return `SEAT ${loneSeat[1].toUpperCase()}`;
        }
      }
    }
  }

  const gateOnly = text.match(/\b(?:Gate|Platform|PF)\s*[:#-]?\s*([A-Z0-9]{1,4})\b/i);
  if (gateOnly) return `GATE ${gateOnly[1].toUpperCase()}`;

  return '';
}

function extractPnr(text) {
  const m = text.match(/\bPNR\s*(?:No\.?|Number)?\s*[:#-]?\s*([A-Z0-9]{4,14})\b/i);
  if (m) return `PNR ${m[1].toUpperCase()}`;
  const t = text.match(/\b(?:Ticket\s*(?:No|Number)|Booking\s*(?:ID|Ref|Code)|Confirmation)\s*[:#-]?\s*([A-Z0-9]{5,14})\b/i);
  if (t) return `ID ${t[1].toUpperCase()}`;
  return '';
}

function extractPrice(text) {
  const m = text.match(/(?:Rs\.?|INR|₹)\s*([0-9,]+(?:\.\d{1,2})?)/i);
  if (m) {
    const clean = m[1].replace(/\.0+$/, '');
    return `RS ${clean}`;
  }
  const usd = text.match(/\$\s*([0-9,]+(?:\.\d{1,2})?)/);
  if (usd) return `$${usd[1]}`;
  return '';
}

function extractJourneyDateTime(lines, fullText) {
  // Prioritize Journey / Departure / Boarding / Check-in / Showtime lines over Dropping lines
  const priorityRe = /\b(?:journey\s*date|departure|departs|boarding|check-?in|showtime|match\s*starts)\b/i;

  const parseDtFrom = (str) => {
    const timeM = str.match(/\b((?:[01]?\d|2[0-3]):[0-5]\d(?:\s?[AP]M)?)\b/i);
    const dateM =
      str.match(/\b(\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?)\b/) ||
      str.match(new RegExp(`\\b(\\d{1,2}\\s+${MONTHS}(?:\\s+\\d{2,4})?)\\b`, 'i'));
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

  // Fallback to first non-dropping line with time/date
  for (const line of lines) {
    if (/\bdropping\b/i.test(line)) continue;
    const dt = parseDtFrom(line);
    if (dt.time) return dt;
  }

  return parseDtFrom(fullText);
}

function extractBoardingPoint(lines) {
  const isPhoneOrDigits = (s) => /^[\d\s+()-]{5,}$/.test(s.trim());
  for (let i = 0; i < lines.length; i++) {
    if (/\bboarding\s*(?:point|at)?\b/i.test(lines[i])) {
      const inline = lines[i].replace(/.*\bboarding\s*(?:point|at)?\s*[:#-]?\s*/i, '').trim();
      if (inline.length >= 4 && !isPhoneOrDigits(inline)) return inline;
      for (let j = i - 1; j >= Math.max(0, i - 4); j--) {
        if (
          lines[j].length >= 4 &&
          !isPhoneOrDigits(lines[j]) &&
          !/\b(?:ticket|price|rs\.?|landmark)\b/i.test(lines[j])
        ) {
          return lines[j];
        }
      }
    }
  }
  return '';
}

function extractFlightOrTrainCode(text, category) {
  if (category === 'flight') {
    const m = text.match(/\b((?:6E|AI|UK|EK|DL|QP|FR|LH|BA|QR)\s?-?\s?\d{2,4})\b/i);
    if (m) return `FLT ${m[1].toUpperCase().replace(/\s+/, ' ')}`;
  }
  if (category === 'train') {
    const m = text.match(/\b(?:Train\s*(?:No\.?)?\s*[:#-]?\s*)?(\d{5})\b/i);
    if (m) return `TRN ${m[1]}`;
  }
  return '';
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

export function extractDocumentFeatures({ text, filename = '' }) {
  const { docClassifier, salienceClassifier } = getModels();
  const salientLines = filterSalientLines(text, salienceClassifier);
  const cleanText = salientLines.join('\n');

  const docPred = docClassifier.predict(cleanText || text);
  const category = docPred.label;

  const route = extractRoute(cleanText) || extractRoute(text);
  const dt = extractJourneyDateTime(salientLines, cleanText);
  const seatOrGate = extractSeatOrGate(cleanText, salientLines);
  const pnr = extractPnr(cleanText);
  const price = extractPrice(cleanText);
  const boarding = extractBoardingPoint(salientLines);
  const code = extractFlightOrTrainCode(cleanText, category);

  const categoryTitles = {
    bus: 'Bus Ticket',
    train: 'Train Ticket',
    flight: 'Flight Ticket',
    hotel: 'Hotel Booking',
    event: 'Event Ticket',
    meeting: 'Meeting',
    bill: 'Bill Due',
    shopping: 'Shopping List',
    general: 'Note',
  };

  let title = categoryTitles[category] || 'Document';
  if (route) {
    title = `${route} (${categoryTitles[category] || 'Trip'})`;
  } else if (code) {
    title = `${code} ${categoryTitles[category] || ''}`.trim();
  }

  // Build concise, high-signal Notes
  const detailLines = [];
  if (route) detailLines.push(`Route: ${route}`);
  if (code) detailLines.push(`Code: ${code}`);
  if (dt.date || dt.time) {
    detailLines.push(`Departure: ${[dt.date, dt.time].filter(Boolean).join(' ')}`);
  }
  if (seatOrGate) detailLines.push(`Seat/Gate: ${seatOrGate}`);
  if (boarding) detailLines.push(`Boarding: ${boarding}`);
  if (pnr) detailLines.push(`Ref: ${pnr}`);
  if (price) detailLines.push(`Fare: ${price}`);

  const summaryNotes =
    detailLines.length > 0
      ? detailLines.join('\n')
      : salientLines.slice(0, 6).join('\n');

  // Build 3 ultra-short 1..21 char OLED cards (most urgent info first)
  const cardCandidates = [];
  if (route) cardCandidates.push(shortenForOled(route));
  else if (code) cardCandidates.push(shortenForOled(code));

  if (dt.date || dt.time) {
    const compactDt = [
      dt.date ? dt.date.replace(/\/\d{4}$/, '') : '',
      dt.time ? dt.time.replace(/\s+(AM|PM)$/, '$1') : '',
    ]
      .filter(Boolean)
      .join(' ');
    cardCandidates.push(shortenForOled(compactDt));
  }

  if (seatOrGate) cardCandidates.push(shortenForOled(seatOrGate));
  if (pnr) cardCandidates.push(shortenForOled(pnr));
  if (boarding) cardCandidates.push(shortenForOled(`BRD ${boarding}`));
  if (price) cardCandidates.push(shortenForOled(price));

  // Deduplicate and ensure 3 cards
  const glanceCards = [];
  for (const c of cardCandidates) {
    if (c && !glanceCards.includes(c)) glanceCards.push(c);
    if (glanceCards.length === 3) break;
  }
  const fallbacks = [
    shortenForOled(title),
    shortenForOled(salientLines[0] || filename || 'TASK READY'),
    'CHECK NOTEE APP',
  ];
  for (const fb of fallbacks) {
    if (glanceCards.length === 3) break;
    if (fb && !glanceCards.includes(fb)) glanceCards.push(fb);
  }
  while (glanceCards.length < 3) {
    glanceCards.push('CHECK NOTEE APP');
  }

  const { dueDate, dueTime } = normalizeIsoDateAndTime(dt);
  const priority =
    category === 'flight' || category === 'train' || category === 'bus' || category === 'bill'
      ? 'high'
      : 'medium';

  return {
    category,
    confidence: Number(docPred.confidence.toFixed(3)),
    title,
    summaryNotes,
    glanceCards,
    details: {
      route: route || null,
      code: code || null,
      date: dt.date || null,
      time: dt.time || null,
      seatOrGate: seatOrGate || null,
      boarding: boarding || null,
      pnr: pnr || null,
      price: price || null,
    },
    dueDate,
    dueTime,
    priority,
    modelSource: 'local_ml',
  };
}
