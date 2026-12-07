const { deleteApp, initializeApp } = require('firebase-admin/app');
const { readDocumentId } = require('../src/access');
const { readGeminiSettings, processGeminiMessageWithRetries } = require('../src/gemini_message_review');

async function main() {
  const settings = readGeminiSettings();
  if (!settings.enabled || !settings.syntheticEnvironment) {
    throw new Error('Recovery requires an enabled synthetic Gemini emulator configuration.');
  }
  const data = { conversationId: process.argv[2], messageId: process.argv[3] };
  const conversationId = readDocumentId(data, 'conversationId');
  const messageId = readDocumentId(data, 'messageId');
  const app = initializeApp({ projectId: settings.projectId });
  try {
    const result = await processGeminiMessageWithRetries(conversationId, messageId, {
      apiKey: process.env.GEMINI_API_KEY,
    });
    console.log(`Message review recovery finished: ${result.status}.`);
  } finally {
    await deleteApp(app);
  }
}

main().catch(() => {
  console.error('Review recovery failed. Check the local emulator settings and document IDs.');
  process.exitCode = 1;
});
