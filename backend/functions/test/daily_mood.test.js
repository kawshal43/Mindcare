const assert = require('node:assert/strict');
const { test } = require('node:test');
const { campusMoodDay } = require('../src/save_daily_mood');

test('daily mood changes at midnight in Sri Lanka', () => {
  assert.equal(campusMoodDay(new Date('2026-12-06T18:29:59Z')), '2026-12-06');
  assert.equal(campusMoodDay(new Date('2026-12-06T18:30:00Z')), '2026-12-07');
});
