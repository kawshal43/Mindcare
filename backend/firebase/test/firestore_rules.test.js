const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { after, before, beforeEach, test } = require('node:test');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  orderBy,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
} = require('firebase/firestore');

let testEnvironment;

test('Gemini processing and request budgets are server-owned', async () => {
  const paths = ['geminiProcessing/synthetic-message', 'geminiUsage/2026-12-07'];
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    for (const recordPath of paths) {
      await setDoc(doc(context.firestore(), recordPath), { status: 'pending', requestCount: 1 });
    }
  });
  for (const db of [userDatabase('student-demo'), userDatabase('counsellor-demo'),
    userDatabase('admin-demo', { admin: true }), testEnvironment.unauthenticatedContext().firestore()]) {
    for (const recordPath of paths) {
      await assertFails(getDoc(doc(db, recordPath)));
      await assertFails(setDoc(doc(db, recordPath), { status: 'completed' }));
      await assertFails(deleteDoc(doc(db, recordPath)));
    }
  }
});

test('admin inbox is owner-only, server-created and can only be marked read', async () => {
  const path = 'adminNotifications/admin-demo/items/synthetic-admin-item';
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), path), {
      title: 'MindCare update', body: 'Open MindCare to view an administrative update.',
      type: 'account', targetId: 'synthetic-account', createdAt: Timestamp.now(), isRead: false, pushStatus: 'pending',
    });
  });
  const owner = userDatabase('admin-demo', { admin: true });
  const reference = doc(owner, path);
  await assertSucceeds(getDoc(reference));
  await assertSucceeds(getDocs(query(collection(owner, 'adminNotifications/admin-demo/items'), orderBy('createdAt', 'desc'))));
  await assertSucceeds(updateDoc(reference, { isRead: true }));
  await assertSucceeds(updateDoc(reference, { isRead: true }));
  for (const change of [{ isRead: false }, { title: 'Changed' }, { type: 'alert' },
    { targetId: 'other' }, { pushStatus: 'accepted' }, { createdAt: serverTimestamp() }, { extra: true }]) {
    await assertFails(updateDoc(reference, change));
  }
  await assertFails(deleteDoc(reference));
  await assertFails(setDoc(doc(owner, 'adminNotifications/admin-demo/items/forged'), { isRead: false }));
  for (const db of [userDatabase('other-admin', { admin: true }), userDatabase('admin-demo'),
    userDatabase('student-demo'), userDatabase('counsellor-demo'), testEnvironment.unauthenticatedContext().firestore()]) {
    await assertFails(getDoc(doc(db, path)));
    await assertFails(updateDoc(doc(db, path), { isRead: true }));
    await assertFails(getDocs(collection(db, 'adminNotifications/admin-demo/items')));
  }
});

test('admin preferences require owner claim, exact fields and fresh timestamps', async () => {
  const owner = userDatabase('admin-demo', { admin: true });
  const reference = doc(owner, 'adminPreferences/admin-demo');
  assert.equal((await assertSucceeds(getDoc(reference))).exists(), false);
  await assertSucceeds(setDoc(reference, { notificationsEnabled: true, updatedAt: serverTimestamp() }));
  await assertSucceeds(setDoc(reference, { notificationsEnabled: false, updatedAt: serverTimestamp() }));
  for (const data of [{ notificationsEnabled: true }, { notificationsEnabled: 'yes', updatedAt: serverTimestamp() },
    { notificationsEnabled: true, updatedAt: Timestamp.fromMillis(0) },
    { notificationsEnabled: true, updatedAt: serverTimestamp(), admin: true }]) {
    await assertFails(setDoc(reference, data));
  }
  await assertFails(deleteDoc(reference));
  await assertFails(getDocs(collection(owner, 'adminPreferences')));
  for (const db of [userDatabase('other-admin', { admin: true }), userDatabase('admin-demo'), userDatabase('student-demo')]) {
    await assertFails(getDoc(doc(db, 'adminPreferences/admin-demo')));
    await assertFails(setDoc(doc(db, 'adminPreferences/admin-demo'), { notificationsEnabled: true, updatedAt: serverTimestamp() }));
  }
});

test('admin notification access does not grant device, receipt or clinical record access', async () => {
  const admin = userDatabase('admin-demo', { admin: true });
  for (const path of ['deviceRegistrations/synthetic', 'pushDeliveries/synthetic',
    'conversations/conversation-demo', 'conversations/conversation-demo/messages/original-demo', 'riskAlerts/alert-demo',
    'userNotifications/student-demo/items/notification-demo']) {
    await assertFails(getDoc(doc(admin, path)));
    await assertFails(setDoc(doc(admin, path), { isRead: true }));
  }
});

for (const [uid, role] of [['student-demo', 'student'], ['counsellor-demo', 'counsellor']]) {
  test(`an admin claim cannot use a matching ${role} profile to enter clinical records`, async () => {
    const moodPath = `userProfiles/${uid}/dailyMoods/2026-12-07`;
    const journalPath = `userProfiles/${uid}/journals/hybrid-demo`;
    await seedSessionForNotes('hybrid-note-demo', 'scheduled');
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), moodPath), { score: 3, updatedAt: Timestamp.now() });
      await setDoc(doc(context.firestore(), journalPath), {
        title: 'Synthetic journal', body: 'Synthetic private fixture', mood: 3,
        createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
      });
    });
    const normal = userDatabase(uid);
    for (const path of [`userProfiles/${uid}`, 'conversations/conversation-demo',
      'conversations/conversation-demo/messages/original-demo', 'sessionRequests/session-demo',
      `userNotifications/${uid}/items/notification-demo`]) {
      await assertSucceeds(getDoc(doc(normal, path)));
    }
    if (role === 'student') {
      await assertSucceeds(getDoc(doc(normal, moodPath)));
      await assertSucceeds(getDoc(doc(normal, journalPath)));
    } else {
      await assertSucceeds(getDoc(doc(normal, 'riskAlerts/alert-demo')));
      await assertSucceeds(getDoc(doc(normal, 'sessionNotes/hybrid-note-demo')));
    }
    await assertSucceeds(setDoc(doc(normal, 'conversations/conversation-demo/messages/normal-control'), {
      senderId: uid, text: 'Synthetic normal participant message.', sentAt: serverTimestamp(),
    }));

    const hybrid = userDatabase(uid, { admin: true });
    for (const path of [`userProfiles/${uid}`, moodPath, journalPath,
      'conversations/conversation-demo', 'conversations/conversation-demo/messages/original-demo',
      'riskAlerts/alert-demo', 'sessionRequests/session-demo', 'sessionNotes/hybrid-note-demo',
      `userNotifications/${uid}/items/notification-demo`, 'counsellorDirectory/counsellor-demo']) {
      await assertFails(getDoc(doc(hybrid, path)));
    }
    await assertFails(updateDoc(doc(hybrid, `userProfiles/${uid}`), { displayName: 'Rejected hybrid name' }));
    await assertFails(setDoc(doc(hybrid, moodPath), { score: 4, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(hybrid, journalPath), { body: 'Rejected journal edit', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(hybrid, `userProfiles/${uid}/journals/new-hybrid`), {
      title: 'Rejected entry', body: '', mood: -1, createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(hybrid, 'conversations/conversation-demo/messages/hybrid-message'), {
      senderId: uid, text: 'Rejected hybrid message.', sentAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(hybrid, 'riskAlerts/alert-demo'), { status: 'reviewed' }));
    await assertFails(updateDoc(doc(hybrid, 'sessionRequests/session-demo'), { status: 'scheduled' }));
    await assertFails(setDoc(doc(hybrid, 'sessionNotes/hybrid-note-demo'), {
      sessionId: 'hybrid-note-demo', counsellorId: uid, summary: 'Rejected hybrid note.', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(hybrid, `userNotifications/${uid}/items/notification-demo`), { isRead: true }));
    for (const path of [`userProfiles/${uid}/dailyMoods`, `userProfiles/${uid}/journals`,
      'conversations/conversation-demo/messages', `userNotifications/${uid}/items`]) {
      await assertFails(getDocs(collection(hybrid, path)));
    }
    await assertFails(getDocs(query(collection(hybrid, 'sessionRequests'),
      where(`${role}Id`, '==', uid), orderBy('requestedStart'))));
    await assertFails(getDocs(query(collection(hybrid, 'riskAlerts'), where('counsellorId', '==', uid))));
  });
}

test('keeps daily moods private and denies client writes', async () => {
  const path = 'userProfiles/student-demo/dailyMoods/2026-12-07';
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), path), {
      score: 4, reflection: 'Synthetic reflection', updatedAt: Timestamp.now(),
    });
  });
  await assertSucceeds(getDoc(doc(userDatabase('student-demo'), path)));
  for (const db of [
    userDatabase('other-student-demo'),
    userDatabase('counsellor-demo'),
    userDatabase('admin-demo', { admin: true }),
  ]) {
    await assertFails(getDoc(doc(db, path)));
  }
  await assertFails(setDoc(doc(userDatabase('student-demo'), path), { score: 5 }));
});

test('keeps journal entries private and validates timestamps and mood', async () => {
  const path = 'userProfiles/student-demo/journals/synthetic';
  const owner = userDatabase('student-demo');
  await assertSucceeds(setDoc(doc(owner, path), {
    title: 'Synthetic note', body: 'Synthetic entry', mood: -1,
    createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(owner, path), { title: 'Edited', updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(owner, path), { mood: 5, updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(owner, path), { createdAt: Timestamp.fromMillis(0), updatedAt: serverTimestamp() }));
  await assertFails(getDoc(doc(userDatabase('other-student-demo'), path)));
  await assertFails(getDoc(doc(userDatabase('admin-demo', { admin: true }), path)));
  await assertFails(getDoc(doc(userDatabase('disabled-student-demo'), 'userProfiles/disabled-student-demo/journals/synthetic')));
});

test('only admins manage resources and students only query published items', async () => {
  const admin = userDatabase('admin-demo', { admin: true });
  const student = userDatabase('student-demo');
  const draft = {
    title: 'Synthetic resource', category: 'Wellbeing', description: 'Sample description',
    published: false, link: '', updatedAt: serverTimestamp(),
  };
  await assertFails(setDoc(doc(student, 'supportResources/one'), draft));
  await assertSucceeds(setDoc(doc(admin, 'supportResources/one'), draft));
  await assertFails(getDoc(doc(student, 'supportResources/one')));
  await assertFails(getDocs(collection(student, 'supportResources')));
  await assertFails(updateDoc(doc(admin, 'supportResources/one'), {
    link: 'http://example.test', updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(admin, 'supportResources/one'), {
    published: true, updatedAt: serverTimestamp(),
  }));
  const published = await assertSucceeds(getDocs(query(
    collection(student, 'supportResources'), where('published', '==', true),
  )));
  assert.equal(published.size, 1);
  await assertFails(getDoc(doc(userDatabase('disabled-student-demo'), 'supportResources/one')));
  await assertSucceeds(deleteDoc(doc(admin, 'supportResources/one')));
});

test('account activity is readable by admins and writable only by the trusted server', async () => {
  const path = 'accountActivity/synthetic';
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), path), {
      action: 'accountEnabled', actorUid: 'admin-demo', accountUid: 'student-demo',
      createdAt: Timestamp.now(),
    });
  });
  const admin = userDatabase('admin-demo', { admin: true });
  await assertSucceeds(getDoc(doc(admin, path)));
  await assertFails(updateDoc(doc(admin, path), { actorUid: 'other-admin' }));
  await assertFails(getDoc(doc(userDatabase('student-demo'), path)));
});

function sampleProfile(role = 'student', status = 'active') {
  return {
    displayName: 'Sample User',
    role,
    status,
    anonymousChat: true,
    notificationsEnabled: false,
    isOnDuty: role === 'counsellor',
    workingStartMinutes: 540,
    workingEndMinutes: 1020,
  };
}

function userDatabase(uid, claims = {}) {
  return testEnvironment.authenticatedContext(uid, {
    auth_time: Math.floor(Date.now() / 1000), ...claims,
  }).firestore();
}

test('a stored cutoff rejects old clinical sessions without blocking fresh ones or status reads', async () => {
  const cutoff = Math.floor(Date.now() / 1000);
  await seedSessionForNotes('cutoff-note-demo', 'scheduled');
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    for (const uid of ['student-demo', 'counsellor-demo']) {
      await updateDoc(doc(context.firestore(), `userProfiles/${uid}`), { authValidAfterSeconds: cutoff });
    }
    await setDoc(doc(context.firestore(), 'userProfiles/student-demo/dailyMoods/cutoff-day'), { score: 3 });
    await setDoc(doc(context.firestore(), 'userProfiles/student-demo/journals/cutoff-entry'), {
      title: 'Synthetic fixture', body: 'Synthetic private record', mood: -1,
      createdAt: Timestamp.now(), updatedAt: Timestamp.now(),
    });
  });
  for (const [uid, role] of [['student-demo', 'student'], ['counsellor-demo', 'counsellor']]) {
    const stale = userDatabase(uid, { auth_time: cutoff - 1 });
    const fresh = userDatabase(uid, { auth_time: cutoff });
    const sharedPaths = ['conversations/conversation-demo', 'conversations/conversation-demo/messages/original-demo',
      'sessionRequests/session-demo', `userNotifications/${uid}/items/notification-demo`, 'counsellorDirectory/counsellor-demo'];
    const paths = role === 'student' ? [...sharedPaths, 'userProfiles/student-demo/dailyMoods/cutoff-day',
      'userProfiles/student-demo/journals/cutoff-entry'] : [...sharedPaths, 'riskAlerts/alert-demo', 'sessionNotes/cutoff-note-demo'];
    for (const path of paths) {
      await assertFails(getDoc(doc(stale, path)));
      await assertSucceeds(getDoc(doc(fresh, path)));
    }
    await assertSucceeds(getDoc(doc(stale, `userProfiles/${uid}`)));
    await assertFails(updateDoc(doc(stale, `userProfiles/${uid}`), { notificationsEnabled: true }));
    await assertFails(setDoc(doc(stale, 'conversations/conversation-demo/messages/stale-session'), {
      senderId: uid, text: 'Rejected synthetic stale session.', sentAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(stale, `userNotifications/${uid}/items/notification-demo`), { isRead: true }));
    await assertFails(getDocs(query(collection(stale, 'sessionRequests'), where(`${role}Id`, '==', uid), orderBy('requestedStart'))));
    await assertSucceeds(updateDoc(doc(fresh, `userNotifications/${uid}/items/notification-demo`), { isRead: true }));
  }
  await assertFails(updateDoc(doc(userDatabase('student-demo', { auth_time: cutoff - 1 }),
    'userProfiles/student-demo/journals/cutoff-entry'), { body: 'Rejected edit', updatedAt: serverTimestamp() }));
  await assertFails(setDoc(doc(userDatabase('counsellor-demo', { auth_time: cutoff - 1 }), 'sessionNotes/cutoff-note-demo'), {
    sessionId: 'cutoff-note-demo', counsellorId: 'counsellor-demo', summary: 'Rejected note.', updatedAt: serverTimestamp(),
  }));
});

test('clients cannot add, lower, raise or remove the server-owned session cutoff', async () => {
  const cutoff = Math.floor(Date.now() / 1000);
  const owner = userDatabase('student-demo', { auth_time: cutoff });
  const reference = doc(owner, 'userProfiles/student-demo');
  await assertFails(updateDoc(reference, { authValidAfterSeconds: 0 }));
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'userProfiles/student-demo'), { authValidAfterSeconds: cutoff });
  });
  for (const value of [0, cutoff + 1, deleteField(), 'invalid']) {
    await assertFails(updateDoc(reference, { authValidAfterSeconds: value }));
  }
  await assertSucceeds(updateDoc(reference, { displayName: 'Synthetic current owner' }));
});

test('malformed cutoff metadata or auth times fail closed while legacy profiles still work', async () => {
  await assertSucceeds(getDoc(doc(userDatabase('student-demo'), 'conversations/conversation-demo')));
  for (const value of ['invalid', null, -1, 1.5]) {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'userProfiles/student-demo'), { authValidAfterSeconds: value });
    });
    await assertFails(getDoc(doc(userDatabase('student-demo'), 'conversations/conversation-demo')));
  }
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'userProfiles/student-demo'), { authValidAfterSeconds: 0 });
  });
  for (const value of ['invalid', null, -1, 1.5]) {
    await assertFails(getDoc(doc(userDatabase('student-demo', { auth_time: value }), 'conversations/conversation-demo')));
  }
});

async function seedSessionForNotes(sessionId, status, withNote = true) {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const firestore = context.firestore();
    await setDoc(doc(firestore, `sessionRequests/${sessionId}`), {
      conversationId: 'conversation-demo',
      studentId: 'student-demo',
      counsellorId: 'counsellor-demo',
      studentAlias: 'Student DEMO01',
      status,
      requestedStart: Timestamp.fromMillis(1000),
      scheduledStart: Timestamp.fromMillis(2000),
      durationMinutes: 30,
      topic: 'Synthetic note session',
      createdAt: Timestamp.fromMillis(1000),
    });
    if (withNote) {
      await setDoc(doc(firestore, `sessionNotes/${sessionId}`), {
        sessionId,
        counsellorId: 'counsellor-demo',
        summary: 'Synthetic saved note.',
        updatedAt: Timestamp.fromMillis(1000),
      });
    }
  });
}

test('follow-up plans stay private and accept bounded text on legacy notes', async () => {
  await seedSessionForNotes('follow-up-demo', 'scheduled');
  const note = doc(userDatabase('counsellor-demo'), 'sessionNotes/follow-up-demo');
  await assertSucceeds(updateDoc(note, { followUpPlan: 'Synthetic agreed follow-up', updatedAt: serverTimestamp() }));
  await assertSucceeds(getDoc(note));
  await assertFails(updateDoc(note, { followUpPlan: 'x'.repeat(10001), updatedAt: serverTimestamp() }));
  await assertFails(updateDoc(note, { followUpPlan: 7, updatedAt: serverTimestamp() }));
  for (const db of [userDatabase('student-demo'), userDatabase('other-counsellor-demo'), userDatabase('admin-demo', { admin: true })]) {
    await assertFails(getDoc(doc(db, 'sessionNotes/follow-up-demo')));
  }
  await assertSucceeds(updateDoc(note, { followUpPlan: '', updatedAt: serverTimestamp() }));
});

before(async () => {
  const projectId = process.env.GCLOUD_PROJECT || 'demo-mindcare';
  if (!projectId.startsWith('demo-')) {
    throw new Error('Rules tests require a demo- project ID.');
  }

  const rules = readFileSync(path.join(__dirname, '../firestore.rules'), 'utf8');
  testEnvironment = await initializeTestEnvironment({
    projectId,
    firestore: { host: '127.0.0.1', port: Number(process.env.FIRESTORE_EMULATOR_HOST?.split(':')[1] || 8080), rules },
  });
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const firestore = context.firestore();
    await setDoc(doc(firestore, 'userProfiles/student-demo'), sampleProfile());
    await setDoc(doc(firestore, 'userProfiles/other-student-demo'), sampleProfile());
    await setDoc(
      doc(firestore, 'userProfiles/counsellor-demo'),
      sampleProfile('counsellor'),
    );
    await setDoc(
      doc(firestore, 'userProfiles/other-counsellor-demo'),
      sampleProfile('counsellor'),
    );
    await setDoc(
      doc(firestore, 'userProfiles/disabled-student-demo'),
      sampleProfile('student', 'disabled'),
    );
    await setDoc(doc(firestore, 'accountDirectory/student-demo'), {
      fullName: 'Sample Student',
      email: 'student@mindcare.test',
      role: 'student',
      status: 'active',
    });
    await setDoc(doc(firestore, 'counsellorDirectory/counsellor-demo'), {
      displayName: 'Sample Counsellor',
      isOnDuty: true,
      status: 'active',
      workingStartMinutes: 540,
      workingEndMinutes: 1020,
    });
    await setDoc(doc(firestore, 'counsellorDirectory/disabled-counsellor-demo'), {
      displayName: 'Disabled Sample Counsellor',
      isOnDuty: false,
      status: 'disabled',
      workingStartMinutes: 540,
      workingEndMinutes: 1020,
    });
    await setDoc(doc(firestore, 'conversations/conversation-demo'), {
      studentId: 'student-demo',
      counsellorId: 'counsellor-demo',
      studentAlias: 'Student DEMO01',
      counsellorName: 'Sample Counsellor',
      lastMessage: 'Synthetic history message',
      lastSenderId: 'student-demo',
      lastMessageId: 'original-demo',
      lastMessageAt: Timestamp.fromMillis(1000),
      studentReadAt: null,
      counsellorReadAt: null,
    });
    await setDoc(doc(firestore, 'conversations/conversation-demo/messages/original-demo'), {
      senderId: 'student-demo',
      text: 'Synthetic history message',
      sentAt: Timestamp.fromMillis(1000),
    });
    await setDoc(doc(firestore, 'riskAlerts/alert-demo'), {
      conversationId: 'conversation-demo',
      messageId: 'original-demo',
      counsellorId: 'counsellor-demo',
      studentAlias: 'Student DEMO01',
      reason: 'Prototype keyword flag',
      status: 'new',
      createdAt: Timestamp.fromMillis(1000),
      acknowledgedAt: null,
      reviewedAt: null,
      reviewNote: '',
      detectorVersion: 'keywords-demo-v1',
    });
    for (const uid of ['student-demo', 'counsellor-demo', 'disabled-student-demo']) {
      await setDoc(doc(firestore, `userNotifications/${uid}/items/notification-demo`), {
        title: 'New support message',
        body: 'Sign in to view a support update.',
        type: 'message',
        conversationId: 'conversation-demo',
        alertId: null,
        createdAt: Timestamp.fromMillis(1000),
        isRead: false,
        pushStatus: 'pending',
      });
    }
    await setDoc(doc(firestore, 'sessionRequests/session-demo'), {
      conversationId: 'conversation-demo',
      studentId: 'student-demo',
      counsellorId: 'counsellor-demo',
      studentAlias: 'Student DEMO01',
      status: 'requested',
      requestedStart: Timestamp.fromMillis(1000),
      scheduledStart: null,
      durationMinutes: 30,
      topic: 'Synthetic session topic',
      createdAt: Timestamp.fromMillis(1000),
    });
    await setDoc(doc(firestore, 'scheduleLocks/private-day-demo'), {
      counsellorId: 'counsellor-demo', date: '2027-01-04', reservations: [],
    });
  });
});

after(async () => {
  if (testEnvironment) {
    await testEnvironment.cleanup();
  }
});

test('unauthenticated clients cannot read profiles or directories', async () => {
  const firestore = testEnvironment.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(firestore, 'userProfiles/student-demo')));
  await assertFails(
    setDoc(doc(firestore, 'userProfiles/anonymous-demo'), sampleProfile()),
  );
  await assertFails(getDocs(collection(firestore, 'accountDirectory')));
  await assertFails(getDoc(doc(firestore, 'counsellorDirectory/counsellor-demo')));
});

test('owners can read only their own profile, including disabled status', async () => {
  const firestore = userDatabase('student-demo');
  const profile = await assertSucceeds(
    getDoc(doc(firestore, 'userProfiles/student-demo')),
  );
  assert.equal(profile.data().role, 'student');
  await assertFails(getDoc(doc(firestore, 'userProfiles/other-student-demo')));
  await assertFails(getDocs(collection(firestore, 'userProfiles')));

  const disabledDatabase = userDatabase('disabled-student-demo');
  const disabledProfile = await assertSucceeds(
    getDoc(doc(disabledDatabase, 'userProfiles/disabled-student-demo')),
  );
  assert.equal(disabledProfile.data().status, 'disabled');
});

test('clients cannot create, delete, promote or enable profiles', async () => {
  const firestore = userDatabase('student-demo');
  const profile = doc(firestore, 'userProfiles/student-demo');
  await assertFails(setDoc(doc(firestore, 'userProfiles/new-demo'), sampleProfile()));
  await assertFails(deleteDoc(profile));
  await assertFails(updateDoc(profile, { role: 'counsellor' }));
  await assertFails(
    updateDoc(profile, { role: 'counsellor', notificationsEnabled: true }),
  );
  const unchangedProfile = await getDoc(profile);
  assert.equal(unchangedProfile.data().notificationsEnabled, false);
  await assertFails(updateDoc(profile, { status: 'disabled' }));
  await assertFails(updateDoc(profile, { privileged: true }));

  const disabledDatabase = userDatabase('disabled-student-demo');
  await assertFails(
    updateDoc(doc(disabledDatabase, 'userProfiles/disabled-student-demo'), {
      status: 'active',
    }),
  );
});

test('active owners can change display name and boolean preferences', async () => {
  const firestore = userDatabase('student-demo');
  const profile = doc(firestore, 'userProfiles/student-demo');
  await assertSucceeds(
    updateDoc(profile, {
      displayName: 'Updated Sample Student',
      anonymousChat: false,
      notificationsEnabled: true,
    }),
  );
  const saved = await getDoc(profile);
  assert.equal(saved.data().displayName, 'Updated Sample Student');
  assert.equal(saved.data().anonymousChat, false);
  assert.equal(saved.data().notificationsEnabled, true);

  await assertFails(updateDoc(profile, { anonymousChat: 'true' }));
  await assertFails(updateDoc(profile, { notificationsEnabled: 1 }));
  await assertFails(updateDoc(profile, { displayName: '   ' }));
  await assertFails(updateDoc(profile, { displayName: 'x'.repeat(81) }));
});

test('students cannot edit duty or working hours', async () => {
  const firestore = userDatabase('student-demo');
  const profile = doc(firestore, 'userProfiles/student-demo');
  await assertFails(updateDoc(profile, { isOnDuty: true }));
  await assertFails(updateDoc(profile, { workingStartMinutes: 600 }));
});

test('counsellors can update duty and valid working hours only', async () => {
  const firestore = userDatabase('counsellor-demo');
  const profile = doc(firestore, 'userProfiles/counsellor-demo');
  await assertSucceeds(
    updateDoc(profile, {
      isOnDuty: false,
      workingStartMinutes: 600,
      workingEndMinutes: 1080,
    }),
  );
  await assertFails(updateDoc(profile, { isOnDuty: 'yes' }));
  await assertFails(updateDoc(profile, { workingStartMinutes: -1 }));
  await assertFails(updateDoc(profile, { workingStartMinutes: 600.5 }));
  await assertFails(updateDoc(profile, { workingEndMinutes: 1441 }));
  await assertFails(updateDoc(profile, { workingEndMinutes: 600 }));
  await assertFails(updateDoc(profile, { role: 'admin' }));
});

test('disabled users cannot edit preferences or read safe directory', async () => {
  const firestore = userDatabase('disabled-student-demo');
  await assertFails(
    updateDoc(doc(firestore, 'userProfiles/disabled-student-demo'), {
      notificationsEnabled: true,
    }),
  );
  await assertFails(getDoc(doc(firestore, 'counsellorDirectory/counsellor-demo')));
});

test('active users can query only active safe counsellor records', async () => {
  const firestore = userDatabase('student-demo');
  const directory = query(
    collection(firestore, 'counsellorDirectory'),
    where('status', '==', 'active'),
  );
  const results = await assertSucceeds(getDocs(directory));
  assert.equal(results.size, 1);
  const fields = Object.keys(results.docs[0].data()).sort();
  assert.deepEqual(fields, [
    'displayName',
    'isOnDuty',
    'status',
    'workingEndMinutes',
    'workingStartMinutes',
  ]);
  await assertFails(getDocs(collection(firestore, 'counsellorDirectory')));
  await assertFails(
    getDoc(doc(firestore, 'counsellorDirectory/disabled-counsellor-demo')),
  );
  await assertFails(
    updateDoc(doc(firestore, 'counsellorDirectory/counsellor-demo'), {
      isOnDuty: false,
    }),
  );
});

test('missing profiles cannot access directory or create a role', async () => {
  const firestore = userDatabase('unprovisioned-demo');
  await assertFails(getDoc(doc(firestore, 'counsellorDirectory/counsellor-demo')));
  await assertFails(
    setDoc(doc(firestore, 'userProfiles/unprovisioned-demo'), sampleProfile()),
  );
});

test('account directory remains read-only and admin-only', async () => {
  const studentDatabase = userDatabase('student-demo');
  await assertFails(getDocs(collection(studentDatabase, 'accountDirectory')));
  await assertFails(
    updateDoc(doc(studentDatabase, 'accountDirectory/student-demo'), {
      role: 'counsellor',
    }),
  );

  const adminDatabase = userDatabase('admin-demo', { admin: true });
  const accounts = await assertSucceeds(
    getDocs(collection(adminDatabase, 'accountDirectory')),
  );
  assert.equal(accounts.size, 1);
  await assertFails(
    updateDoc(doc(adminDatabase, 'accountDirectory/student-demo'), {
      status: 'disabled',
    }),
  );
  await assertFails(getDoc(doc(adminDatabase, 'userProfiles/student-demo')));
});

test('only active participants can read conversation history', async () => {
  for (const uid of ['student-demo', 'counsellor-demo']) {
    const firestore = userDatabase(uid);
    await assertSucceeds(getDoc(doc(firestore, 'conversations/conversation-demo')));
    const history = await assertSucceeds(
      getDocs(collection(firestore, 'conversations/conversation-demo/messages')),
    );
    assert.equal(history.size, 1);
  }
  for (const uid of ['other-student-demo', 'disabled-student-demo']) {
    const firestore = userDatabase(uid);
    await assertFails(getDoc(doc(firestore, 'conversations/conversation-demo')));
    await assertFails(getDocs(collection(firestore, 'conversations/conversation-demo/messages')));
  }
  const adminDatabase = userDatabase('admin-demo', { admin: true });
  await assertFails(getDoc(doc(adminDatabase, 'conversations/conversation-demo')));
});

test('conversation lists must constrain the signed-in participant', async () => {
  const studentDatabase = userDatabase('student-demo');
  const studentInbox = query(
    collection(studentDatabase, 'conversations'),
    where('studentId', '==', 'student-demo'),
    orderBy('lastMessageAt', 'desc'),
  );
  const studentResults = await assertSucceeds(getDocs(studentInbox));
  assert.equal(studentResults.size, 1);
  await assertFails(getDocs(collection(studentDatabase, 'conversations')));
  await assertFails(getDocs(query(
    collection(studentDatabase, 'conversations'),
    where('studentId', '==', 'other-student-demo'),
  )));

  const counsellorDatabase = userDatabase('counsellor-demo');
  await assertSucceeds(getDocs(query(
    collection(counsellorDatabase, 'conversations'),
    where('counsellorId', '==', 'counsellor-demo'),
    orderBy('lastMessageAt', 'desc'),
  )));
});

test('participants can send bounded multiline text with server timestamps', async () => {
  const studentDatabase = userDatabase('student-demo');
  const counsellorDatabase = userDatabase('counsellor-demo');
  await assertSucceeds(setDoc(
    doc(studentDatabase, 'conversations/conversation-demo/messages/student-reply'),
    { senderId: 'student-demo', text: 'First synthetic line.\nSecond line.', sentAt: serverTimestamp() },
  ));
  await assertSucceeds(setDoc(
    doc(counsellorDatabase, 'conversations/conversation-demo/messages/counsellor-reply'),
    { senderId: 'counsellor-demo', text: 'x'.repeat(4000), sentAt: serverTimestamp() },
  ));
});

test('message creation refuses sender spoofing, private metadata and invalid text', async () => {
  const firestore = userDatabase('student-demo');
  const invalidMessages = [
    { senderId: 'counsellor-demo', text: 'Synthetic text', sentAt: serverTimestamp() },
    { senderId: 'student-demo', text: '', sentAt: serverTimestamp() },
    { senderId: 'student-demo', text: ' \n\t ', sentAt: serverTimestamp() },
    { senderId: 'student-demo', text: 'x'.repeat(4001), sentAt: serverTimestamp() },
    { senderId: 'student-demo', text: 42, sentAt: serverTimestamp() },
    { senderId: 'student-demo', text: 'Synthetic text', sentAt: Timestamp.fromMillis(1000) },
    { senderId: 'student-demo', text: 'Synthetic text', sentAt: serverTimestamp(), role: 'admin' },
  ];
  for (let index = 0; index < invalidMessages.length; index += 1) {
    await assertFails(setDoc(
      doc(firestore, `conversations/conversation-demo/messages/invalid-${index}`),
      invalidMessages[index],
    ));
  }
  const unrelatedDatabase = userDatabase('other-student-demo');
  await assertFails(setDoc(
    doc(unrelatedDatabase, 'conversations/conversation-demo/messages/unrelated-demo'),
    { senderId: 'other-student-demo', text: 'Synthetic text', sentAt: serverTimestamp() },
  ));
});

test('clients cannot edit sent messages or write conversation ownership and read markers', async () => {
  const firestore = userDatabase('student-demo');
  const original = doc(firestore, 'conversations/conversation-demo/messages/original-demo');
  await assertFails(updateDoc(original, { text: 'Changed synthetic text' }));
  await assertFails(deleteDoc(original));
  await assertFails(setDoc(original, {
    senderId: 'student-demo', text: 'Synthetic history message', sentAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(firestore, 'conversations/conversation-demo'), {
    counsellorId: 'other-counsellor-demo',
  }));
  await assertFails(updateDoc(doc(firestore, 'conversations/conversation-demo'), {
    studentReadAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(firestore, 'conversations/forged-conversation'), {
    studentId: 'student-demo', counsellorId: 'counsellor-demo',
  }));
});

test('disabled recipients block new sends while active participants retain history', async () => {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'userProfiles/counsellor-demo'), { status: 'disabled' });
  });
  const firestore = userDatabase('student-demo');
  await assertSucceeds(getDoc(doc(firestore, 'conversations/conversation-demo')));
  await assertSucceeds(getDocs(collection(firestore, 'conversations/conversation-demo/messages')));
  await assertFails(setDoc(
    doc(firestore, 'conversations/conversation-demo/messages/blocked-send'),
    { senderId: 'student-demo', text: 'Synthetic text', sentAt: serverTimestamp() },
  ));
  const disabledCounsellor = userDatabase('counsellor-demo');
  await assertFails(getDoc(doc(disabledCounsellor, 'conversations/conversation-demo')));
});

test('risk alerts are readable only by the assigned active counsellor', async () => {
  const firestore = userDatabase('counsellor-demo');
  await assertSucceeds(getDoc(doc(firestore, 'riskAlerts/alert-demo')));
  const alerts = await assertSucceeds(getDocs(query(
    collection(firestore, 'riskAlerts'),
    where('counsellorId', '==', 'counsellor-demo'),
    orderBy('createdAt', 'desc'),
  )));
  assert.equal(alerts.size, 1);
  await assertFails(getDocs(collection(firestore, 'riskAlerts')));
  for (const uid of ['student-demo', 'other-student-demo', 'other-counsellor-demo']) {
    await assertFails(getDoc(doc(userDatabase(uid), 'riskAlerts/alert-demo')));
  }
  await assertFails(getDoc(doc(userDatabase('admin-demo', { admin: true }), 'riskAlerts/alert-demo')));
});

test('even the assigned counsellor cannot forge or directly review an alert', async () => {
  const firestore = userDatabase('counsellor-demo');
  const alert = doc(firestore, 'riskAlerts/alert-demo');
  await assertFails(updateDoc(alert, { status: 'reviewed' }));
  await assertFails(deleteDoc(alert));
  await assertFails(setDoc(doc(firestore, 'riskAlerts/forged-alert'), {
    counsellorId: 'counsellor-demo', status: 'new',
  }));
  await assertFails(getDoc(doc(firestore, 'riskSettings/prototype')));
  await assertFails(getDoc(doc(firestore, 'messageProcessing/private-demo')));
});

test('notifications are private to their active recipient', async () => {
  for (const uid of ['student-demo', 'counsellor-demo']) {
    const firestore = userDatabase(uid);
    await assertSucceeds(getDoc(doc(firestore, `userNotifications/${uid}/items/notification-demo`)));
    await assertSucceeds(getDocs(collection(firestore, `userNotifications/${uid}/items`)));
  }
  await assertFails(getDoc(doc(
    userDatabase('other-student-demo'), 'userNotifications/student-demo/items/notification-demo',
  )));
  await assertFails(getDoc(doc(
    userDatabase('disabled-student-demo'), 'userNotifications/disabled-student-demo/items/notification-demo',
  )));
});

test('notification recipients may only mark an existing notification read', async () => {
  const firestore = userDatabase('student-demo');
  const notification = doc(firestore, 'userNotifications/student-demo/items/notification-demo');
  await assertSucceeds(updateDoc(notification, { isRead: true }));
  await assertSucceeds(updateDoc(notification, { isRead: true }));
  await assertFails(updateDoc(notification, { isRead: false }));
  await assertFails(updateDoc(notification, { isRead: 'true' }));
  await assertFails(updateDoc(notification, { isRead: true, title: 'Forged title' }));
  await assertFails(updateDoc(notification, { pushStatus: 'accepted' }));
  await assertFails(deleteDoc(notification));
  await assertFails(setDoc(doc(firestore, 'userNotifications/student-demo/items/forged'), {
    title: 'Forged title', isRead: false,
  }));
});

test('disabling an assigned counsellor hides alerts without deleting pending review', async () => {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'userProfiles/counsellor-demo'), { status: 'disabled' });
  });
  const firestore = userDatabase('counsellor-demo');
  await assertFails(getDoc(doc(firestore, 'riskAlerts/alert-demo')));
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'userProfiles/counsellor-demo'), { status: 'active' });
  });
  const restored = await assertSucceeds(getDoc(doc(firestore, 'riskAlerts/alert-demo')));
  assert.equal(restored.data().status, 'new');
});

test('device bindings and push receipts remain server-only even for their owner or an admin', async () => {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'deviceRegistrations/device-demo'), {
      uid: 'student-demo', installationId: 'SyntheticFID000000000001', platform: 'web',
      updatedAt: Timestamp.fromMillis(1000), targetType: 'fid',
    });
    await setDoc(doc(context.firestore(), 'pushDeliveries/delivery-demo'), {
      uid: 'student-demo', notificationId: 'notification-demo', status: 'claimed',
    });
  });
  for (const firestore of [
    userDatabase('student-demo'),
    userDatabase('other-student-demo'),
    userDatabase('admin-demo', { admin: true }),
  ]) {
    await assertFails(getDoc(doc(firestore, 'deviceRegistrations/device-demo')));
    await assertFails(getDocs(collection(firestore, 'deviceRegistrations')));
    await assertFails(updateDoc(doc(firestore, 'deviceRegistrations/device-demo'), { uid: 'other-student-demo' }));
    await assertFails(deleteDoc(doc(firestore, 'deviceRegistrations/device-demo')));
    await assertFails(getDoc(doc(firestore, 'pushDeliveries/delivery-demo')));
    await assertFails(updateDoc(doc(firestore, 'pushDeliveries/delivery-demo'), { status: 'accepted' }));
    await assertFails(getDoc(doc(firestore, 'pushSettings/current')));
  }
});

test('session records and lists are private to their active participants', async () => {
  for (const [uid, field] of [['student-demo', 'studentId'], ['counsellor-demo', 'counsellorId']]) {
    const firestore = userDatabase(uid);
    await assertSucceeds(getDoc(doc(firestore, 'sessionRequests/session-demo')));
    const sessions = await assertSucceeds(getDocs(query(
      collection(firestore, 'sessionRequests'), where(field, '==', uid), orderBy('requestedStart'),
    )));
    assert.equal(sessions.size, 1);
    await assertFails(getDocs(collection(firestore, 'sessionRequests')));
  }
  for (const uid of ['other-student-demo', 'other-counsellor-demo']) {
    await assertFails(getDoc(doc(userDatabase(uid), 'sessionRequests/session-demo')));
  }
  await assertFails(getDoc(doc(userDatabase('admin-demo', { admin: true }), 'sessionRequests/session-demo')));
});

test('session status and schedule locks cannot be written by clients', async () => {
  for (const uid of ['student-demo', 'counsellor-demo']) {
    const firestore = userDatabase(uid);
    await assertFails(updateDoc(doc(firestore, 'sessionRequests/session-demo'), { status: 'scheduled' }));
    await assertFails(deleteDoc(doc(firestore, 'sessionRequests/session-demo')));
    await assertFails(setDoc(doc(firestore, 'sessionRequests/forged-session'), {
      studentId: 'student-demo', counsellorId: 'counsellor-demo', status: 'scheduled',
    }));
    await assertFails(getDoc(doc(firestore, 'scheduleLocks/private-day-demo')));
    await assertFails(updateDoc(doc(firestore, 'scheduleLocks/private-day-demo'), { reservations: [] }));
  }
});

test('assigned counsellors can read scheduled notes and open an empty scheduled editor', async () => {
  await seedSessionForNotes('note-scheduled-demo', 'scheduled');
  await seedSessionForNotes('note-empty-demo', 'scheduled', false);
  const firestore = userDatabase('counsellor-demo');
  const saved = await assertSucceeds(getDoc(doc(firestore, 'sessionNotes/note-scheduled-demo')));
  assert.equal(saved.data().summary, 'Synthetic saved note.');
  const empty = await assertSucceeds(getDoc(doc(firestore, 'sessionNotes/note-empty-demo')));
  assert.equal(empty.exists(), false);
  await assertSucceeds(setDoc(doc(firestore, 'sessionNotes/note-empty-demo'), {
    sessionId: 'note-empty-demo', counsellorId: 'counsellor-demo',
    summary: 'Synthetic first note.', updatedAt: serverTimestamp(),
  }));
});

test('scheduled note edits require valid nonblank content and a fresh server timestamp', async () => {
  await seedSessionForNotes('note-edit-demo', 'scheduled');
  const firestore = userDatabase('counsellor-demo');
  const reference = doc(firestore, 'sessionNotes/note-edit-demo');
  await assertFails(updateDoc(reference, { summary: 'An edit without its save timestamp.' }));
  await assertSucceeds(setDoc(reference, {
    sessionId: 'note-edit-demo', counsellorId: 'counsellor-demo',
    summary: 'Updated synthetic note.\nSecond line.', updatedAt: serverTimestamp(),
  }));
  assert.equal((await getDoc(reference)).data().summary, 'Updated synthetic note.\nSecond line.');
  await assertSucceeds(setDoc(reference, {
    sessionId: 'note-edit-demo', counsellorId: 'counsellor-demo',
    summary: 'x'.repeat(10000), updatedAt: serverTimestamp(),
  }));
});

test('students, other counsellors and admins cannot read notes and nobody can list or delete them', async () => {
  await seedSessionForNotes('note-private-demo', 'scheduled');
  for (const uid of ['student-demo', 'other-student-demo', 'other-counsellor-demo']) {
    await assertFails(getDoc(doc(userDatabase(uid), 'sessionNotes/note-private-demo')));
  }
  await assertFails(getDoc(doc(userDatabase('admin-demo', { admin: true }), 'sessionNotes/note-private-demo')));
  await assertFails(getDoc(doc(userDatabase('counsellor-demo', { admin: true }), 'sessionNotes/note-private-demo')));
  const firestore = userDatabase('counsellor-demo');
  await assertFails(getDocs(collection(firestore, 'sessionNotes')));
  await assertFails(getDocs(query(collection(firestore, 'sessionNotes'), where('counsellorId', '==', 'counsellor-demo'))));
  await assertFails(deleteDoc(doc(firestore, 'sessionNotes/note-private-demo')));
});

test('note writes reject field spoofing, extra fields, blank text and invalid timestamps', async () => {
  await seedSessionForNotes('note-validation-demo', 'scheduled');
  const firestore = userDatabase('counsellor-demo');
  const reference = doc(firestore, 'sessionNotes/note-validation-demo');
  const valid = {
    sessionId: 'note-validation-demo', counsellorId: 'counsellor-demo',
    summary: 'Synthetic replacement note.', updatedAt: serverTimestamp(),
  };
  const invalidNotes = [
    { ...valid, sessionId: 'another-session' },
    { ...valid, counsellorId: 'other-counsellor-demo' },
    { ...valid, studentName: 'Unrequested synthetic field' },
    { ...valid, summary: '' },
    { ...valid, summary: ' \n\t ' },
    { ...valid, summary: 'x'.repeat(10001) },
    { ...valid, summary: 42 },
    { ...valid, updatedAt: Timestamp.fromMillis(1000) },
    { sessionId: valid.sessionId, counsellorId: valid.counsellorId, summary: valid.summary },
  ];
  for (const data of invalidNotes) {
    await assertFails(setDoc(reference, data));
  }
  assert.equal((await getDoc(reference)).data().summary, 'Synthetic saved note.');
});

test('cancellation preserves saved notes but blocks later edits or new notes', async () => {
  await seedSessionForNotes('note-cancelled-demo', 'scheduled');
  await seedSessionForNotes('note-cancelled-empty-demo', 'cancelled', false);
  const firestore = userDatabase('counsellor-demo');
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'sessionRequests/note-cancelled-demo'), { status: 'cancelled' });
  });
  const reference = doc(firestore, 'sessionNotes/note-cancelled-demo');
  assert.equal((await assertSucceeds(getDoc(reference))).data().summary, 'Synthetic saved note.');
  await assertFails(setDoc(reference, {
    sessionId: 'note-cancelled-demo', counsellorId: 'counsellor-demo',
    summary: 'A late edit must be rejected.', updatedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(firestore, 'sessionNotes/note-cancelled-empty-demo'), {
    sessionId: 'note-cancelled-empty-demo', counsellorId: 'counsellor-demo',
    summary: 'A new cancelled-session note must be rejected.', updatedAt: serverTimestamp(),
  }));
  for (const status of ['requested', 'declined']) {
    const sessionId = `note-${status}-demo`;
    await seedSessionForNotes(sessionId, status);
    await assertFails(getDoc(doc(firestore, `sessionNotes/${sessionId}`)));
    await assertFails(setDoc(doc(firestore, `sessionNotes/${sessionId}`), {
      sessionId, counsellorId: 'counsellor-demo', summary: 'Synthetic note.', updatedAt: serverTimestamp(),
    }));
  }
});

test('note access fails closed for missing or mismatched parent participants and existing note ownership', async () => {
  await seedSessionForNotes('note-parent-demo', 'scheduled');
  const firestore = userDatabase('counsellor-demo');
  const reference = doc(firestore, 'sessionNotes/note-parent-demo');
  const data = {
    sessionId: 'note-parent-demo', counsellorId: 'counsellor-demo',
    summary: 'Synthetic replacement.', updatedAt: serverTimestamp(),
  };
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'sessionRequests/note-parent-demo'), { studentId: 'other-student-demo' });
  });
  await assertFails(getDoc(reference));
  await assertFails(setDoc(reference, data));
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'sessionRequests/note-parent-demo'), {
      studentId: 'student-demo', conversationId: 'missing-conversation',
    });
  });
  await assertFails(getDoc(reference));
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'sessionRequests/note-parent-demo'), { conversationId: 'conversation-demo' });
    await updateDoc(doc(context.firestore(), 'sessionNotes/note-parent-demo'), { counsellorId: 'other-counsellor-demo' });
  });
  await assertFails(getDoc(reference));
  await assertFails(setDoc(reference, data));
});

test('disabled counsellors cannot read or edit their saved notes', async () => {
  await seedSessionForNotes('note-disabled-demo', 'scheduled');
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'userProfiles/counsellor-demo'), { status: 'disabled' });
  });
  const firestore = userDatabase('counsellor-demo');
  const reference = doc(firestore, 'sessionNotes/note-disabled-demo');
  await assertFails(getDoc(reference));
  await assertFails(setDoc(reference, {
    sessionId: 'note-disabled-demo', counsellorId: 'counsellor-demo',
    summary: 'Synthetic disabled write.', updatedAt: serverTimestamp(),
  }));
});
