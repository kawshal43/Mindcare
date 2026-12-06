const assert = require('node:assert/strict');
const test = require('node:test');

const { findRiskKeyword } = require('../src/find_risk_keyword');

test('ordinary synthetic text does not match', () => {
  const result = findRiskKeyword('The sample lesson starts at ten.', [
    'demo review',
  ]);

  assert.equal(result, null);
});

test('matches a configured phrase without case sensitivity', () => {
  const result = findRiskKeyword('This is a DEMO REVIEW.', ['demo review']);

  assert.equal(result, 'demo review');
});

test('normalizes whitespace and returns the original configured phrase', () => {
  const configuredPhrase = '  Demo   Review  ';
  const result = findRiskKeyword('Please run a demo\n\t review now.', [
    configuredPhrase,
  ]);

  assert.equal(result, configuredPhrase);
});

test('accepts punctuation and message edges as phrase boundaries', () => {
  assert.equal(findRiskKeyword('(demo review)!', ['demo review']), 'demo review');
  assert.equal(findRiskKeyword('demo review', ['demo review']), 'demo review');
});

test('does not match inside longer words or identifiers', () => {
  const syntheticMessages = [
    'predemo review',
    'demo reviewer',
    'demo review2',
    'demo review_sample',
    'édemo review',
    'demo reviewé',
  ];

  for (const message of syntheticMessages) {
    assert.equal(findRiskKeyword(message, ['demo review']), null);
  }
});

test('finds a later complete phrase after an incomplete match', () => {
  const result = findRiskKeyword('A demo reviewer ran the demo review.', [
    'demo review',
  ]);

  assert.equal(result, 'demo review');
});

test('matches configured punctuation literally', () => {
  assert.equal(findRiskKeyword('Run demo.flag now.', ['demo.flag']), 'demo.flag');
  assert.equal(findRiskKeyword('Run demoXflag now.', ['demo.flag']), null);
});

test('returns the first matching phrase in configuration order', () => {
  const result = findRiskKeyword('Sample beta follows sample alpha.', [
    'sample alpha',
    'sample beta',
  ]);

  assert.equal(result, 'sample alpha');
});

test('empty configuration has no built-in matching phrases', () => {
  assert.equal(findRiskKeyword('This is a demo review.', []), null);
});

test('empty and whitespace-only messages do not match', () => {
  assert.equal(findRiskKeyword('', ['demo review']), null);
  assert.equal(findRiskKeyword(' \n\t ', ['demo review']), null);
});

test('rejects malformed messages and configurations', () => {
  assert.throws(() => findRiskKeyword(null, []), /message must be a string/);
  assert.throws(() => findRiskKeyword(42, []), /message must be a string/);
  assert.throws(
    () => findRiskKeyword('Sample text.', null),
    /configuredKeywords must be an array/,
  );
  assert.throws(
    () => findRiskKeyword('Sample text.', ['demo review', 42]),
    /configuredKeywords must contain only strings/,
  );
  assert.throws(
    () => findRiskKeyword('demo review', ['demo review', ' \n ']),
    /configuredKeywords must not contain blank phrases/,
  );
});

test('matches literal text without interpreting its context', () => {
  const result = findRiskKeyword('Do not use the demo review label here.', [
    'demo review',
  ]);

  assert.equal(result, 'demo review');
});
