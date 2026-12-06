const assert = require('node:assert/strict');
const test = require('node:test');

const authUrl = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const functionsUrl = 'http://127.0.0.1:5001/demo-mindcare/us-central1';
const databaseName = 'projects/demo-mindcare/databases/(default)';
const firestoreUrl = `http://127.0.0.1:8080/v1/${databaseName}`;

async function fetchJson(url, options) {
  const response = await fetch(url, options);
  if (!response.ok) {
    throw new Error(`Local emulator request failed with status ${response.status}.`);
  }
  return response.json();
}

function requestOptions(token, body) {
  return {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify(body),
  };
}

async function signIn(email) {
  const response = await fetchJson(`${authUrl}/accounts:signInWithPassword?key=demo-key`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      email,
      password: 'MindCareDemo123!',
      returnSecureToken: true,
    }),
  });
  assert.equal(typeof response.idToken, 'string');
  return response.idToken;
}

async function callFunction(name, token, data) {
  const response = await fetchJson(`${functionsUrl}/${name}`, requestOptions(token, { data }));
  return response.result;
}

function messageWrite(conversationId, messageId, senderId, text) {
  return {
    update: {
      name: `${databaseName}/documents/conversations/${conversationId}/messages/${messageId}`,
      fields: { senderId: { stringValue: senderId }, text: { stringValue: text } },
    },
    updateTransforms: [{ fieldPath: 'sentAt', setToServerValue: 'REQUEST_TIME' }],
  };
}

async function readDocument(token, documentPath) {
  return fetchJson(`${firestoreUrl}/documents/${documentPath}`, {
    headers: { Authorization: `Bearer ${token}` },
  });
}

async function waitForField(token, documentPath, fieldName, expectedValue) {
  for (let attempt = 0; attempt < 40; attempt += 1) {
    const document = await readDocument(token, documentPath);
    if (document.fields[fieldName]?.stringValue === expectedValue) {
      return document;
    }
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  throw new Error('The local Firestore trigger did not update the expected field.');
}

test('HTTP callables and automatic triggers support protected two-way messages and read state', async () => {
  const [studentToken, counsellorToken, otherToken] = await Promise.all([
    signIn('student@mindcare.test'),
    signIn('counsellor@mindcare.test'),
    signIn('other.student@mindcare.test'),
  ]);
  const opened = await callFunction('openConversation', studentToken, {
    counsellorId: 'counsellor-demo',
  });
  const repeated = await callFunction('openConversation', studentToken, {
    counsellorId: 'counsellor-demo',
  });
  assert.equal(opened.conversationId, repeated.conversationId);
  const conversationId = opened.conversationId;
  const suffix = Date.now();
  const studentMessageId = `runtime-student-${suffix}`;
  const counsellorMessageId = `runtime-counsellor-${suffix}`;

  await fetchJson(`${firestoreUrl}/documents:commit`, requestOptions(studentToken, {
    writes: [messageWrite(
      conversationId, studentMessageId, 'student-demo', 'Synthetic runtime student message',
    )],
  }));
  await waitForField(counsellorToken, `conversations/${conversationId}`, 'lastMessageId', studentMessageId);
  const studentMessage = await readDocument(
    counsellorToken, `conversations/${conversationId}/messages/${studentMessageId}`,
  );
  assert.equal(studentMessage.fields.senderId.stringValue, 'student-demo');

  await fetchJson(`${firestoreUrl}/documents:commit`, requestOptions(counsellorToken, {
    writes: [messageWrite(
      conversationId, counsellorMessageId, 'counsellor-demo', 'Synthetic runtime counsellor reply',
    )],
  }));
  await waitForField(studentToken, `conversations/${conversationId}`, 'lastMessageId', counsellorMessageId);
  await callFunction('markConversationRead', studentToken, {
    conversationId,
    messageId: counsellorMessageId,
  });
  const conversation = await readDocument(studentToken, `conversations/${conversationId}`);
  const reply = await readDocument(
    studentToken, `conversations/${conversationId}/messages/${counsellorMessageId}`,
  );
  assert.equal(
    conversation.fields.studentReadAt.timestampValue,
    reply.fields.sentAt.timestampValue,
  );

  const blockedRead = await fetch(`${firestoreUrl}/documents/conversations/${conversationId}`, {
    headers: { Authorization: `Bearer ${otherToken}` },
  });
  assert.equal(blockedRead.status, 403);
  const blockedSpoof = await fetch(`${firestoreUrl}/documents:commit`, requestOptions(studentToken, {
    writes: [messageWrite(conversationId, `spoof-${suffix}`, 'counsellor-demo', 'Synthetic spoof fixture')],
  }));
  assert.equal(blockedSpoof.status, 403);
});

test('profile updates automatically synchronize the safe counsellor directory', async () => {
  const token = await signIn('counsellor@mindcare.test');
  const profileName = `${databaseName}/documents/userProfiles/counsellor-demo`;
  await fetchJson(`${firestoreUrl}/documents:commit`, requestOptions(token, {
    writes: [{
      update: {
        name: profileName,
        fields: { displayName: { stringValue: 'Runtime Sample Counsellor' } },
      },
      updateMask: { fieldPaths: ['displayName'] },
    }],
  }));
  const directory = await waitForField(
    token, 'counsellorDirectory/counsellor-demo', 'displayName', 'Runtime Sample Counsellor',
  );
  assert.deepEqual(Object.keys(directory.fields).sort(), [
    'displayName', 'isOnDuty', 'status', 'workingEndMinutes', 'workingStartMinutes',
  ]);

  await fetchJson(`${firestoreUrl}/documents:commit`, requestOptions(token, {
    writes: [{
      update: {
        name: profileName,
        fields: { displayName: { stringValue: 'Sample Counsellor' } },
      },
      updateMask: { fieldPaths: ['displayName'] },
    }],
  }));
  await waitForField(token, 'counsellorDirectory/counsellor-demo', 'displayName', 'Sample Counsellor');
});
