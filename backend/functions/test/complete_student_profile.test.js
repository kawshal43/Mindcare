const assert = require('node:assert/strict');
const test = require('node:test');
const {
  checkStudentEmail,
  completeStudentProfile,
} = require('../src/complete_student_profile');

test('demo registration accepts synthetic test domains only', () => {
  checkStudentEmail('student@mindcare.test', false, true);
  assert.throws(
    () => checkStudentEmail('student@example.org', true, true),
    { code: 'permission-denied' },
  );
});

test('live registration needs verified email and configured allowed domains', () => {
  assert.throws(
    () => checkStudentEmail('student@example.edu', false, false, {
      allowedEmailDomains: ['example.edu'],
    }),
    { code: 'failed-precondition' },
  );
  assert.throws(
    () => checkStudentEmail('student@example.edu', true, false),
    { code: 'failed-precondition' },
  );
  checkStudentEmail('student@EXAMPLE.EDU', true, false, {
    allowedEmailDomains: ['example.edu'],
  });
});

test('live registration matches exact domains without invented eligibility rules', () => {
  for (const email of ['student@sub.example.edu', 'student@otherexample.edu']) {
    assert.throws(
      () => checkStudentEmail(email, true, false, {
        allowedEmailDomains: ['example.edu'],
      }),
      { code: 'permission-denied' },
    );
  }
  assert.throws(
    () => checkStudentEmail('student@example.edu', true, false, {
      allowedEmailDomains: ['example.edu', null],
    }),
    { code: 'failed-precondition' },
  );
});

test('profile completion requires authentication and refuses admin claims', async () => {
  await assert.rejects(
    completeStudentProfile({ data: { displayName: 'Sample Student' } }),
    { code: 'unauthenticated' },
  );
  await assert.rejects(
    completeStudentProfile({
      auth: { uid: 'admin-demo', token: { admin: true } },
      data: { displayName: 'Sample Student' },
    }),
    { code: 'permission-denied' },
  );
});

test('profile completion rejects invalid names and client-supplied access fields', async () => {
  const invalidRequests = [
    null,
    {},
    { displayName: '   ' },
    { displayName: 'x'.repeat(81) },
    { displayName: 'Sample Student', role: 'counsellor' },
    { displayName: 'Sample Student', status: 'active' },
    { displayName: 'Sample Student', authValidAfterSeconds: 0 },
  ];
  for (const data of invalidRequests) {
    await assert.rejects(
      completeStudentProfile({ auth: { uid: 'student-demo', token: {} }, data }),
      { code: 'invalid-argument' },
    );
  }
});
