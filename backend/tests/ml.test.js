import test from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { shortenForOled, extractDocumentFeatures } from '../src/ml/extractor.js';

test('shortenForOled compacts long travel strings to <= 21 uppercase ASCII chars', () => {
  const card = shortenForOled('Departure Boarding Point Kharadi Bypass Station');
  assert.ok(card.length >= 1 && card.length <= 21);
  assert.equal(card, card.toUpperCase());
  assert.ok(!card.includes('|'));
});

test('extractDocumentFeatures classifies bus ticket and ignores cancellation noise', () => {
  const res = extractDocumentFeatures({
    filename: 'bus_ticket.pdf',
    text: [
      'Baneshwari Tours And Travels',
      'Pune-Shirpur on Thursday, 10 December 2026',
      'Journey Date and Time 10/12/2026, 07:50 PM',
      'Passenger Details Seat no',
      'Jayesh C',
      'PNR No: 124688',
      'Rs. 630.0',
      'Cancellation policy',
      'Before 3rd Dec 07:00 PM Rs 540(90%)',
      'Terms and conditions',
    ].join('\n'),
  });

  assert.equal(res.category, 'bus');
  assert.equal(res.modelSource, 'local_ml_rag');
  assert.equal(res.glanceCards.length, 3);
  for (const c of res.glanceCards) {
    assert.ok(c.length >= 1 && c.length <= 21, `Card too long: ${c}`);
  }
  assert.ok(res.summaryNotes.includes('Pune -> Shirpur'));
  assert.ok(!res.summaryNotes.toLowerCase().includes('cancellation'));
});

test('extractDocumentFeatures extracts invoice without travel fields (no seat/boarding)', () => {
  const res = extractDocumentFeatures({
    filename: 'aws_invoice.pdf',
    text: [
      'TAX INVOICE',
      'Amazon Web Services',
      'Invoice No: INV-2026-0842',
      'Total Amount Rs 29500',
      'Due Date 27/12/2026',
      'This is a computer generated invoice and does not require signature',
    ].join('\n'),
  });

  assert.equal(res.category, 'invoice');
  assert.equal(res.glanceCards.length, 3);
  assert.ok(!res.summaryNotes.includes('Seat/Gate'));
  assert.ok(!res.summaryNotes.includes('Boarding'));
  assert.ok(res.summaryNotes.includes('29500'));
});

test('extractDocumentFeatures handles unseen open-domain documents (medical prescription & exam admit card)', () => {
  const rx = extractDocumentFeatures({
    filename: 'prescription.txt',
    text: [
      'Apollo Clinic Medical Prescription',
      'Dr. A. Mehta (MD)',
      'Tab Augmentin 625mg - 1 tab twice daily for 5 days',
      'Follow-up Appointment: 28/12/2026 10:30 AM',
      'Token: 19',
    ].join('\n'),
  });
  assert.equal(rx.glanceCards.length, 3);
  assert.ok(rx.summaryNotes.includes('28/12/2026'));

  const exam = extractDocumentFeatures({
    filename: 'admit_card.pdf',
    text: [
      'University Semester Exam Admit Card',
      'Roll No: CS2026042',
      'Exam Date: 05/01/2027 09:30 AM',
      'Venue: Main Hall Room 302',
    ].join('\n'),
  });
  assert.equal(exam.glanceCards.length, 3);
  assert.ok(exam.summaryNotes.includes('CS2026042'));
  assert.equal(exam.dueDate, '2027-01-05');
});

test('Hybrid RAG retrieves key clauses & entities for legal, shipping, and banking docs', () => {
  const lease = extractDocumentFeatures({
    filename: 'lease.pdf',
    text: [
      'RESIDENTIAL RENTAL AGREEMENT',
      'Monthly Rent: Rs 16500',
      'Security Deposit: Rs 40000',
      'Effective Date: 01/01/2027',
      'All disputes subject to local jurisdiction only',
      'Terms and conditions apply',
    ].join('\n'),
  });
  assert.equal(lease.modelSource, 'local_ml_rag');
  assert.ok(lease.details.ragTopics.includes('legal_contract'));
  assert.ok(lease.details.ragChunks.length > 0);
  assert.ok(lease.summaryNotes.includes('16500'));

  const ship = extractDocumentFeatures({
    filename: 'tracking.txt',
    text: 'BlueDart Shipment Tracking\nAWB 77120938102\nExpected Delivery Today 07:00 PM\nKothrud Pune',
  });
  assert.ok(ship.details.ragTopics.includes('logistics_shipping'));
  assert.equal(ship.glanceCards.length, 3);
});

test('extractDocumentFeatures extracts meeting without fare or seat', () => {
  const res = extractDocumentFeatures({
    filename: 'meeting.txt',
    text: 'Zoom Call Client Architecture Review\nTomorrow 11:30 AM\nMeeting ID 849 2019 4412 Passcode 928174',
  });

  assert.equal(res.category, 'meeting');
  assert.equal(res.glanceCards.length, 3);
  assert.ok(!res.summaryNotes.includes('Fare:'));
  assert.ok(!res.summaryNotes.includes('Seat/Gate:'));
  assert.ok(res.summaryNotes.includes('11:30 AM'));
});

test('extractDocumentFeatures extracts general Wi-Fi note without fare or seat', () => {
  const res = extractDocumentFeatures({
    filename: 'wifi.txt',
    text: 'Home WiFi Credentials\nNetwork SSID: HomeFiber_5G\nPassword: SkyBlue#8841',
  });

  assert.equal(res.category, 'general');
  assert.equal(res.glanceCards.length, 3);
  assert.ok(!res.summaryNotes.includes('Fare:'));
  assert.ok(!res.summaryNotes.includes('Seat/Gate:'));
  assert.ok(res.glanceCards.some((c) => c.includes('HOMEFIBER_5G')));
});

test('POST /api/v1/ml/extract extracts flight details cleanly', async () => {
  const resp = await request(app)
    .post('/api/v1/ml/extract')
    .send({
      filename: 'flight.txt',
      text: 'IndiGo Boarding Pass Flight 6E 2041 DEL to BOM Departure 08:15 AM Gate 24B Seat 12A PNR X9K4LP',
    });

  assert.equal(resp.status, 200);
  assert.equal(resp.body.success, true);
  assert.equal(resp.body.data.category, 'flight');
  assert.equal(resp.body.data.glanceCards.length, 3);
  assert.equal(resp.body.data.dueTime, '08:15');
});
