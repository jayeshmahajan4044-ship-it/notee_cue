import fs from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';

const QUERIES = [
  {
    name: 'Flight boarding pass',
    filename: 'flight.txt',
    text: 'IndiGo Flight 6E 2041 DEL to BOM\nDeparture 08:15 AM\nGate 24B Seat 12A\nPNR X9K4LP\nFare Rs 5420',
    expectAnyCard: ['DEL -> BOM', 'GATE 24B SEAT 12A', '08:15AM'],
  },
  {
    name: 'Tax Invoice',
    filename: 'invoice.txt',
    text: 'TAX INVOICE\nAmazon Web Services\nInvoice No: INV-2026-0842\nDue Date 27/12/2026\nTotal Amount Rs 29500\nThis is a computer generated invoice.',
    expectAnyCard: ['27/12', 'RS 29500', 'REF INV-2026-0842'],
  },
  {
    name: 'Medical prescription',
    filename: 'rx.txt',
    text: 'Apollo Clinic Medical Prescription\nDr. A. Mehta (MD)\nTab Augmentin 625mg 1 tab twice daily\nFollow-up Appointment: 28/12/2026 10:30 AM\nToken: 19',
    expectAnyCard: ['28/12 10:30AM', 'TOKEN 19'],
  },
  {
    name: 'Exam admit card',
    filename: 'admit.txt',
    text: 'University Semester Exam Admit Card\nRoll No: CS2026042\nExam Date: 05/01/2027 09:30 AM\nVenue: Main Hall Room 302',
    expectAnyCard: ['05/01 09:30AM', 'ROOM 302', 'REF CS2026042'],
  },
  {
    name: 'Shipping tracking',
    filename: 'tracking.txt',
    text: 'BlueDart Shipment Tracking\nAWB: 77120938102\nExpected Delivery: Today 07:00 PM\nDestination: Kothrud Pune',
    expectAnyCard: ['REF 77120938102', 'BLUEDART'],
  },
  {
    name: 'Meeting invite',
    filename: 'meeting.txt',
    text: 'Zoom Call Client Architecture Review\nTime: 11:30 AM\nMeeting ID: 84920194412\nPasscode: 928174',
    expectAnyCard: ['11:30AM', 'PASS 928174', 'REF 84920194412'],
  },
  {
    name: 'Legal rental agreement',
    filename: 'lease.txt',
    text: 'RESIDENTIAL RENTAL AGREEMENT\nMonthly Rent: Rs 16500\nEffective Date: 01/01/2027\nFlat 402',
    expectAnyCard: ['RS 16500', '01/01'],
  },
  {
    name: 'Wi-Fi credentials',
    filename: 'wifi.txt',
    text: 'Home WiFi Credentials\nNetwork SSID: HomeFiber_5G\nPassword: SkyBlue#8841',
    expectAnyCard: ['WIFI HOMEFIBER_5G', 'PASS SKYBLUE#8841'],
  },
];

test('GET /api/v1/ml/health reports colab_pkl ready', async () => {
  const res = await request(app).get('/api/v1/ml/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.data.modelSource, 'colab_pkl');
});

test('POST /api/v1/ml/extract handles every query type without 3-card cap', async () => {
  for (const q of QUERIES) {
    const res = await request(app)
      .post('/api/v1/ml/extract')
      .send({ filename: q.filename, text: q.text });

    assert.equal(res.status, 200, `${q.name} failed status`);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.modelSource, 'open_pkl');
    const cards = res.body.data.glanceCards;
    assert.ok(cards.length >= 1 && cards.length <= 8, `${q.name} card count: ${cards.length}`);
    for (const card of cards) {
      assert.ok(card.length >= 1 && card.length <= 21, `${q.name} card too long: ${card}`);
      assert.ok(!card.includes('|'), `${q.name} card contains |: ${card}`);
    }
    const matched = q.expectAnyCard.some((exp) => cards.some((c) => c.includes(exp)));
    assert.ok(matched, `${q.name} cards ${JSON.stringify(cards)} missed expected ${JSON.stringify(q.expectAnyCard)}`);
  }

  // Verify Flight extracts > 3 cards (no 3-card limit!)
  const flightRes = await request(app)
    .post('/api/v1/ml/extract')
    .send({ filename: QUERIES[0].filename, text: QUERIES[0].text });
  assert.ok(flightRes.body.data.glanceCards.length > 3, `Expected >3 cards, got ${flightRes.body.data.glanceCards.length}`);
});

test('POST /api/v1/ml/extract parses real sample_invoice.pdf if present', async () => {
  const samplePdf = 'C:/Users/bossj/.gemini/antigravity/brain/d1cfca95-a337-45c6-9fa3-9ea27db8f3cf/scratch/sample_docs/sample_invoice.pdf';
  if (!fs.existsSync(samplePdf)) return;
  const b64 = fs.readFileSync(samplePdf).toString('base64');
  const res = await request(app)
    .post('/api/v1/ml/extract')
    .send({ filename: 'sample_invoice.pdf', fileBase64: b64 });
  assert.equal(res.status, 200);
  assert.ok(res.body.data.glanceCards.some((c) => c.includes('$93.50') || c.includes('INV-3337')));
});
