import test from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';

test('GET /api/v1/ml/health reports colab_pkl ready', async () => {
  const res = await request(app).get('/api/v1/ml/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.data.modelSource, 'colab_pkl');
});

test('POST /api/v1/ml/extract runs Colab notee_cue_ml.pkl and returns 3 <=21-char OLED cards', async () => {
  const res = await request(app)
    .post('/api/v1/ml/extract')
    .send({
      filename: 'flight.txt',
      text: 'IndiGo Flight 6E 2041 DEL to BOM Departure 08:15 AM Gate 24B Seat 12A PNR X9K4LP',
    });

  assert.equal(res.status, 200);
  assert.equal(res.body.success, true);
  assert.equal(res.body.data.modelSource, 'colab_pkl');
  assert.equal(res.body.data.category, 'travel');
  assert.equal(res.body.data.glanceCards.length, 3);
  for (const card of res.body.data.glanceCards) {
    assert.ok(card.length >= 1 && card.length <= 21, `Card too long: ${card}`);
    assert.ok(!card.includes('|'));
  }
});
