const assert = require('node:assert/strict');
const test = require('node:test');
const { campusDateFor, parseUtcStart, sessionIdFor, validateCampusSlot, readSessionMode, readMeetingDetails } = require('../src/sessions');

const officeHours = { isOnDuty: true, workingStartMinutes: 540, workingEndMinutes: 1020 };
const now = Date.parse('2026-12-01T00:00:00Z');

test('session modes retain an honest default for older records', () => {
  assert.equal(readSessionMode(undefined), 'unspecified');
  for (const mode of ['online', 'campus', 'unspecified']) assert.equal(readSessionMode(mode), mode);
  for (const mode of [null, '', 'video-call', {}, 1]) {
    assert.throws(() => readSessionMode(mode), { code: 'invalid-argument' });
  }
});

test('meeting instructions are optional plain text with a bounded length', () => {
  assert.equal(readMeetingDetails(undefined), '');
  assert.equal(readMeetingDetails('  Campus room 2  '), 'Campus room 2');
  for (const details of [null, 1, {}, 'x'.repeat(501)]) {
    assert.throws(() => readMeetingDetails(details), { code: 'invalid-argument' });
  }
});

test('session timestamps accept UTC whole minutes and reject invalid or normalized dates', () => {
  assert.equal(parseUtcStart('2027-01-04T03:30:00.000000Z').toDate().toISOString(), '2027-01-04T03:30:00.000Z');
  for (const value of [
    '2027-01-04T09:00:00+05:30',
    '2027-01-04T03:30:00',
    '2027-02-30T03:30:00Z',
    '2027-01-04T03:30:01Z',
    '2027-01-04T03:30:00.000001Z',
  ]) {
    assert.throws(() => parseUtcStart(value), { code: 'invalid-argument' });
  }
});

test('weekday validation uses the Sri Lanka campus day rather than the UTC day', () => {
  const midnightMonday = parseUtcStart('2027-01-03T18:30:00Z');
  const allDay = { isOnDuty: true, workingStartMinutes: 0, workingEndMinutes: 1440 };
  assert.equal(campusDateFor(midnightMonday), '2027-01-04');
  assert.equal(validateCampusSlot(midnightMonday, allDay, now).date, '2027-01-04');
  assert.throws(
    () => validateCampusSlot(parseUtcStart('2027-01-08T23:00:00Z'), allDay, now),
    { code: 'failed-precondition' },
  );
});

test('sessions fit completely within working hours and last exactly thirty minutes', () => {
  const opening = validateCampusSlot(parseUtcStart('2027-01-04T03:30:00Z'), officeHours, now);
  const closing = validateCampusSlot(parseUtcStart('2027-01-04T11:00:00Z'), officeHours, now);
  assert.equal(opening.end.toMillis() - opening.start.toMillis(), 30 * 60 * 1000);
  assert.equal(closing.end.toDate().toISOString(), '2027-01-04T11:30:00.000Z');
  for (const value of ['2027-01-04T03:29:00Z', '2027-01-04T11:01:00Z']) {
    assert.throws(() => validateCampusSlot(parseUtcStart(value), officeHours, now), {
      code: 'failed-precondition',
    });
  }
});

test('new slots require an on-duty counsellor and a future time within 365 days', () => {
  const start = parseUtcStart('2027-01-05T03:30:00Z');
  assert.throws(() => validateCampusSlot(start, { ...officeHours, isOnDuty: false }, now), {
    code: 'failed-precondition',
  });
  assert.throws(() => validateCampusSlot(start, officeHours, start.toMillis()), {
    code: 'failed-precondition',
  });
  const exactly365DaysEarlier = Date.parse('2026-01-05T03:30:00Z');
  validateCampusSlot(start, officeHours, exactly365DaysEarlier);
  assert.throws(
    () => validateCampusSlot(parseUtcStart('2027-01-05T03:31:00Z'), officeHours, exactly365DaysEarlier),
    { code: 'failed-precondition' },
  );
});

test('request identity includes the student and a stable client nonce', () => {
  const requestId = 'A'.repeat(20);
  assert.equal(sessionIdFor('student-one', requestId), sessionIdFor('student-one', requestId));
  assert.notEqual(sessionIdFor('student-one', requestId), sessionIdFor('student-two', requestId));
  assert.notEqual(sessionIdFor('student-one', requestId), sessionIdFor('student-one', 'B'.repeat(20)));
});
