// This prototype matches configured phrases; it does not assess clinical risk.
function findRiskKeyword(message, configuredKeywords) {
  if (typeof message !== 'string') {
    throw new TypeError('message must be a string.');
  }
  if (!Array.isArray(configuredKeywords)) {
    throw new TypeError('configuredKeywords must be an array.');
  }

  for (const keyword of configuredKeywords) {
    if (typeof keyword !== 'string') {
      throw new TypeError('configuredKeywords must contain only strings.');
    }
    if (keyword.trim().length === 0) {
      throw new RangeError('configuredKeywords must not contain blank phrases.');
    }
  }

  const normalizedMessage = normalizeText(message);

  for (const keyword of configuredKeywords) {
    const normalizedKeyword = normalizeText(keyword);
    let matchStart = normalizedMessage.indexOf(normalizedKeyword);

    while (matchStart !== -1) {
      const matchEnd = matchStart + normalizedKeyword.length;
      const beforeMatch = normalizedMessage.slice(0, matchStart);
      const afterMatch = normalizedMessage.slice(matchEnd);

      // Avoid matching a phrase inside a longer word or identifier.
      const startsInsideWord = /[\p{L}\p{M}\p{N}_]$/u.test(beforeMatch);
      const endsInsideWord = /^[\p{L}\p{M}\p{N}_]/u.test(afterMatch);
      if (!startsInsideWord && !endsInsideWord) {
        return keyword;
      }

      matchStart = normalizedMessage.indexOf(normalizedKeyword, matchStart + 1);
    }
  }

  return null;
}

function normalizeText(text) {
  const lowercaseText = text.toLowerCase();
  return lowercaseText.trim().replace(/\s+/g, ' ');
}

module.exports = { findRiskKeyword };
