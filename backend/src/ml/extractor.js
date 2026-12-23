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
  [/\bINVOICE\b/g, 'INV'],
  [/\bRECEIPT\b/g, 'RCPT'],
  [/\bACCOUNT\b/g, 'ACC'],
  [/\bCONSUMER\b/g, 'CONS'],
  [/\bPASSWORD\b/g, 'PASS'],
  [/\bMEETING\b/g, 'MTG'],
  [/\bAPPOINTMENT\b/g, 'APPT'],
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
  /\b(?:cancellation\s*policy|cancellation\s*charges|before\s+\d|from\s+\d.*until|inclusive\s+of\s+gst|excluding\s+gst|how\s+to\s+cancel|my\s+bookings|need\s+help|redbuddy|24x7\s+support|quick\s+resolution|multilingual|terms\s+and\s+conditions|cashback|wallet\s+balance|hurray|wkhtmltopdf|qt\s*\d|adobe\s+identity|computer\s+generated|photo\s+id\s+proof|follow\s+us|thank\s+you\s+for\s+shopping|goods\s+once\s+sold|think\s+before\s+you\s+print|unsubscribe)\b/i;

function filterSalientLines(rawText, salienceClassifier) {
  const lines = String(rawText || '')
    .split(/\r?\n/)
    .map((l) => l.replace(/\s+/g, ' ').trim())
    .filter((l) => l.length >= 2 && !/^[-_=|*•]+$/.test(l));

  const kept = [];
  for (const line of lines) {
    if (NOISE_LINE_RE.test(line)) continue;
    const pred = salienceClassifier.predict(line);
    const hasStrongEntity =
      /\b(?:pnr|seat|coach|berth|gate|terminal|platform|boarding|dropping|journey|departure|check-?in|screen|meeting|due|invoice|receipt|total|payable|amount|bill|order|consumer|account|ssid|pass|token|deadline)\b/i.test(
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
  const m1 = text.match(
    /\b([A-Z][a-zA-Z]{2,14})\s*(?:->|-|to)\s*([A-Z][a-zA-Z]{2,14})(?=\s+on\b|\s*,|\s*$|\s+\d)/
  );
  if (m1) {
    const a = m1[1].trim();
    const b = m1[2].trim();
    if (
      !/^(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|mon|tue|wed|thu|fri|sat|sun|ac|non|net|tax)$/i.test(a) &&
      !/^(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|mon|tue|wed|thu|fri|sat|sun|ac|non|net|tax)$/i.test(b)
    ) {
      return `${a} -> ${b}`;
    }
  }
  const m2 = text.match(/\b([A-Z]{3})\s*(?:->|-|TO)\s*([A-Z]{3})\b/);
  if (m2) return `${m2[1]} -> ${m2[2]}`;

  const fromTo = text.match(
    /\bFrom\s+([A-Za-z ]{3,18}?)\s+To\s+([A-Za-z ]{3,18}?)(?=\s+(?:Dep|Train|Flight|Bus|PNR|Date|\d|$))/i
  );
  if (fromTo) return `${fromTo[1].trim()} -> ${fromTo[2].trim()}`;

  return '';
}

function extractSeatOrGate(text, lines) {
  const coachSeat = text.match(
    /\bCoach\s*[:#-]?\s*([A-Z0-9]{1,4})\b.*?\b(?:Seat|Berth)\s*(?:no\.?)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b/i
  );
  if (coachSeat) return `COACH ${coachSeat[1].toUpperCase()} SEAT ${coachSeat[2].toUpperCase()}`;

  const gateSeat = text.match(
    /\bGate\s*[:#-]?\s*([A-Z0-9]{1,4})\b.*?\bSeat\s*(?:no\.?)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b/i
  );
  if (gateSeat) return `GATE ${gateSeat[1].toUpperCase()} SEAT ${gateSeat[2].toUpperCase()}`;

  const seatDirect = text.match(/\bSeat\s*(?:no\.?|number)?\s*[:#-]?\s*([A-Z0-9]{1,4})\b/i);
  if (seatDirect && !/^(?:NO|IS|ON|BASIS|ALLOWED|S)$/i.test(seatDirect[1])) {
    return `SEAT ${seatDirect[1].toUpperCase()}`;
  }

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
  const t = text.match(
    /\b(?:Ticket\s*(?:No|Number)|Booking\s*(?:ID|Ref|Code|PIN)|Confirmation(?:\s*Code)?)\s*[:#-]?\s*([A-Z0-9-]{4,16})\b/i
  );
  if (t) return `ID ${t[1].toUpperCase()}`;
  return '';
}

function extractPrice(text) {
  // Prefer Total / Grand Total / Net Payable / Amount Due if present
  const totalMatch = text.match(
    /\b(?:Grand\s*Total|Total\s*(?:Amount|Due|Payable|Order\s*Value|Charges|Paid)?|Net\s*Payable|Amount\s*(?:Due|Payable|Paid)?)\s*[:#-]?\s*(?:Rs\.?|INR|₹|\$|€)?\s*([0-9,]+(?:\.\d{1,2})?)/i
  );
  if (totalMatch) {
    const clean = totalMatch[1].replace(/\.00?$/, '');
    const isUsd = /\$/i.test(totalMatch[0]);
    return isUsd ? `$${clean}` : `RS ${clean}`;
  }
  const m = text.match(/(?:Rs\.?|INR|₹)\s*([0-9,]+(?:\.\d{1,2})?)/i);
  if (m) {
    const clean = m[1].replace(/\.0+$/, '');
    return `RS ${clean}`;
  }
  const usd = text.match(/\$\s*([0-9,]+(?:\.\d{1,2})?)/);
  if (usd) return `$${usd[1]}`;
  return '';
}

function extractDateTime(lines, fullText) {
  const priorityRe =
    /\b(?:journey\s*date|departure|departs|boarding|check-?in|showtime|match\s*starts|due\s*date|due|effective|appointment|deadline)\b/i;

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

  for (const line of lines) {
    if (/\bdropping\b/i.test(line)) continue;
    const dt = parseDtFrom(line);
    if (dt.time || dt.date) return dt;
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

function extractInvoiceOrBillRef(text) {
  const m = text.match(
    /\b(?:Invoice\s*(?:No\.?|Number|#)|Bill\s*(?:No\.?|#)|Order\s*(?:ID|No|#)|PO\s*(?:Number|No|#)|Consumer\s*(?:No\.?)?|Account\s*(?:ID|No\.?)?|Waybill\s*#?)\s*[:#-]?\s*([A-Z0-9-]{4,18})\b/i
  );
  if (m) return `REF ${m[1].toUpperCase()}`;
  return '';
}

function extractMeetingInfo(text) {
  const link = text.match(/\b((?:meet\.google\.com|teams\.microsoft\.com|zoom\.us)\/[a-z0-9-]+)\b/i);
  if (link) return link[1];
  const id = text.match(/\bMeeting\s*ID\s*[:#-]?\s*([\d\s-]{8,16})/i);
  if (id) return `ID ${id[1].replace(/\s+/g, '')}`;
  const token = text.match(/\bToken\s*(?:No\.?)?\s*[:#-]?\s*([A-Z0-9]{1,8})\b/i);
  if (token) return `TOKEN ${token[1].toUpperCase()}`;
  const room = text.match(/\b(?:Conference\s*)?Room\s*[:#-]?\s*([A-Z0-9]{1,6})\b/i);
  if (room) return `ROOM ${room[1].toUpperCase()}`;
  return '';
}

function extractShoppingItems(text) {
  const cleaned = text
    .replace(/^(?:grocery|supermarket|pharmacy|hardware|stationery|fruit|kitchen|weekend|gym)?\s*(?:shopping|market|store|pickup|packing|bag)?\s*(?:list|items|checklist)\s*[:#-]?\s*/i, '')
    .replace(/^buy\s+/i, '');
  const parts = cleaned
    .split(/[,;\n•]+/)
    .map((s) => s.trim())
    .filter((s) => s.length >= 2);
  if (parts.length >= 2) return parts.slice(0, 6);
  // Space-separated list fallback
  const words = cleaned.split(/\s+/).filter((w) => w.length >= 3);
  return words.slice(0, 6);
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

  // Classify on raw text snippet (preserves header cues like TAX INVOICE / RESUME / MEMO)
  const docPred = docClassifier.predict(String(text || '').slice(0, 4000) || cleanText);
  const category = docPred.label;

  const categoryTitles = {
    bus: 'Bus Ticket',
    train: 'Train Ticket',
    flight: 'Flight Ticket',
    hotel: 'Hotel Booking',
    event: 'Event Ticket',
    meeting: 'Meeting',
    invoice: 'Invoice',
    receipt: 'Receipt',
    bill: 'Bill Due',
    shopping: 'Shopping List',
    general: 'Document',
  };

  const dt = extractDateTime(salientLines, cleanText);
  let title = categoryTitles[category] || 'Document';
  const detailLines = [];
  const cardCandidates = [];
  const details = {};

  if (['bus', 'train', 'flight', 'hotel', 'event'].includes(category)) {
    const route = extractRoute(cleanText) || extractRoute(text);
    const seatOrGate = extractSeatOrGate(cleanText, salientLines);
    const pnr = extractPnr(cleanText);
    const price = extractPrice(cleanText);
    const boarding = extractBoardingPoint(salientLines);
    const code = extractFlightOrTrainCode(cleanText, category);

    if (route) title = `${route} (${categoryTitles[category]})`;
    else if (code) title = `${code} ${categoryTitles[category]}`;

    if (route) detailLines.push(`Route: ${route}`);
    if (code) detailLines.push(`Code: ${code}`);
    if (dt.date || dt.time) detailLines.push(`Departure: ${[dt.date, dt.time].filter(Boolean).join(' ')}`);
    if (seatOrGate) detailLines.push(`Seat/Gate: ${seatOrGate}`);
    if (boarding) detailLines.push(`Boarding: ${boarding}`);
    if (pnr) detailLines.push(`Ref: ${pnr}`);
    if (price) detailLines.push(`Fare: ${price}`);

    if (route) cardCandidates.push(shortenForOled(route));
    else if (code) cardCandidates.push(shortenForOled(code));
    if (dt.date || dt.time) {
      const compactDt = [
        dt.date ? dt.date.replace(/\/\d{4}$/, '') : '',
        dt.time ? dt.time.replace(/\s+(AM|PM)$/, '$1') : '',
      ].filter(Boolean).join(' ');
      cardCandidates.push(shortenForOled(compactDt));
    }
    if (seatOrGate) cardCandidates.push(shortenForOled(seatOrGate));
    if (pnr) cardCandidates.push(shortenForOled(pnr));
    if (price) cardCandidates.push(shortenForOled(price));

    Object.assign(details, { route: route || null, code: code || null, date: dt.date || null, time: dt.time || null, seatOrGate: seatOrGate || null, boarding: boarding || null, pnr: pnr || null, price: price || null });
  } else if (['invoice', 'receipt', 'bill'].includes(category)) {
    const refNo = extractInvoiceOrBillRef(cleanText);
    const amount = extractPrice(cleanText);
    const vendor = salientLines.find((l) => l.length >= 3 && l.length <= 42 && !/^(?:tax\s*invoice|receipt|bill)$/i.test(l)) || '';

    if (vendor && !/\d{5,}/.test(vendor)) title = `${vendor} (${categoryTitles[category]})`;
    if (vendor) detailLines.push(`Issuer: ${vendor}`);
    if (refNo) detailLines.push(`Ref: ${refNo}`);
    if (amount) detailLines.push(`Amount: ${amount}`);
    if (dt.date || dt.time) detailLines.push(`Due/Date: ${[dt.date, dt.time].filter(Boolean).join(' ')}`);

    cardCandidates.push(shortenForOled(vendor || categoryTitles[category]));
    if (amount) cardCandidates.push(shortenForOled(amount));
    if (dt.date) cardCandidates.push(shortenForOled(`DUE ${dt.date.replace(/\/\d{4}$/, '')}`));
    if (refNo) cardCandidates.push(shortenForOled(refNo));

    Object.assign(details, { vendor: vendor || null, refNo: refNo || null, amount: amount || null, date: dt.date || null });
  } else if (category === 'meeting') {
    const meetingInfo = extractMeetingInfo(cleanText);
    const topic = salientLines[0] || 'Meeting';
    title = topic.length <= 48 ? topic : 'Meeting';

    detailLines.push(`Topic: ${topic}`);
    if (dt.date || dt.time) detailLines.push(`Time: ${[dt.date, dt.time].filter(Boolean).join(' ')}`);
    if (meetingInfo) detailLines.push(`Access: ${meetingInfo}`);

    cardCandidates.push(shortenForOled(topic));
    if (dt.date || dt.time) cardCandidates.push(shortenForOled([dt.date, dt.time].filter(Boolean).join(' ')));
    if (meetingInfo) cardCandidates.push(shortenForOled(meetingInfo));

    Object.assign(details, { topic, meetingInfo: meetingInfo || null, date: dt.date || null, time: dt.time || null });
  } else if (category === 'shopping') {
    const items = extractShoppingItems(cleanText);
    if (items.length > 0) detailLines.push(`Items: ${items.join(', ')}`);
    for (const item of items.slice(0, 3)) {
      cardCandidates.push(shortenForOled(item));
    }
    Object.assign(details, { items });
  } else {
    // General documents: memos, emails, resumes, study notes, Wi-Fi, reminders
    const wifiPass = cleanText.match(/\b(?:Pass(?:word)?|Pass\s*Key)\s*[:#-]?\s*(\S{4,24})/i);
    const ssid = cleanText.match(/\b(?:(?:Network\s+)?SSID|Network)\s*[:#-]?\s*([A-Za-z0-9_.-]{3,24})/i);
    const firstLine = salientLines[0] || filename || 'Note';
    title = firstLine.length <= 48 ? firstLine : `${firstLine.slice(0, 45)}...`;

    if (ssid) detailLines.push(`Wi-Fi: ${ssid[1]}`);
    if (wifiPass) detailLines.push(`Password: ${wifiPass[1]}`);
    if (dt.date || dt.time) detailLines.push(`When: ${[dt.date, dt.time].filter(Boolean).join(' ')}`);
    for (const l of salientLines.slice(0, 5)) {
      if (!detailLines.includes(l)) detailLines.push(l);
    }

    if (ssid) cardCandidates.push(shortenForOled(`WIFI ${ssid[1]}`));
    if (wifiPass) cardCandidates.push(shortenForOled(`PASS ${wifiPass[1]}`));
    if (dt.date || dt.time) cardCandidates.push(shortenForOled([dt.date, dt.time].filter(Boolean).join(' ')));
    for (const l of salientLines) {
      if (cardCandidates.length >= 3) break;
      cardCandidates.push(shortenForOled(l));
    }
  }

  const summaryNotes =
    detailLines.length > 0 ? detailLines.join('\n') : salientLines.slice(0, 6).join('\n');

  const glanceCards = [];
  for (const c of cardCandidates) {
    if (c && !glanceCards.includes(c)) glanceCards.push(c);
    if (glanceCards.length === 3) break;
  }
  const fallbacks = [shortenForOled(title), shortenForOled(salientLines[0] || filename || 'TASK READY'), 'CHECK NOTEE APP'];
  for (const fb of fallbacks) {
    if (glanceCards.length === 3) break;
    if (fb && !glanceCards.includes(fb)) glanceCards.push(fb);
  }
  while (glanceCards.length < 3) glanceCards.push('CHECK NOTEE APP');

  const { dueDate, dueTime } = normalizeIsoDateAndTime(dt);
  const priority = ['bus', 'train', 'flight', 'bill', 'invoice'].includes(category) ? 'high' : 'medium';

  return {
    category,
    confidence: Number(docPred.confidence.toFixed(3)),
    title,
    summaryNotes,
    glanceCards,
    details,
    dueDate,
    dueTime,
    priority,
    modelSource: 'local_ml',
  };
}
