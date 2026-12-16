import admin from 'firebase-admin';

const dryRun = process.env.DRY_RUN === 'true';
const rawSa = process.env.FIREBASE_SERVICE_ACCOUNT;

if (!rawSa) {
  console.error('FIREBASE_SERVICE_ACCOUNT secret is not set. Exiting.');
  process.exit(1);
}

const serviceAccount = JSON.parse(rawSa);
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const db = admin.firestore();
const messaging = admin.messaging();

/**
 * Sends an FCM push (when tokens exist) and persists an in-app notification
 * under `users/{uid}/notifications` so the Notification Inbox is always populated.
 */
async function dispatchToUsers({
  userIds,
  prefKey,
  title,
  body,
  type,
  route,
  data = {},
}) {
  const uniqueIds = Array.from(new Set(userIds.filter(Boolean)));
  if (!uniqueIds.length) return;

  const tokens = [];
  const tokenOwners = new Map();
  const inboxWrites = [];

  for (const uid of uniqueIds) {
    const userSnap = await db.collection('users').doc(uid).get();
    if (!userSnap.exists) continue;
    const user = userSnap.data() || {};
    const prefs = user.notificationPreferences || {};
    if (prefKey && prefs[prefKey] === false) continue;

    const notifRef = db.collection('users').doc(uid).collection('notifications').doc();
    inboxWrites.push({
      ref: notifRef,
      payload: {
        notificationId: notifRef.id,
        title,
        body,
        type,
        route,
        data,
        isRead: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        readAt: null,
      },
    });

    const userTokens = Array.isArray(user.fcmTokens) ? user.fcmTokens : [];
    for (const token of userTokens) {
      if (typeof token === 'string' && token.length > 0) {
        tokens.push(token);
        tokenOwners.set(token, uid);
      }
    }
  }

  if (dryRun) {
    console.log(`[DRY_RUN] Would write ${inboxWrites.length} inbox docs and send ${tokens.length} FCM messages for "${title}".`);
    return;
  }

  for (const item of inboxWrites) {
    await item.ref.set(item.payload);
  }

  if (!tokens.length) return;

  const stringData = Object.fromEntries(
    Object.entries({ ...data, type, route, inboxSaved: 'true' }).map(([k, v]) => [k, String(v)])
  );

  const response = await messaging.sendEachForMulticast({
    tokens,
    notification: { title, body },
    data: stringData,
  });

  // Clean up unregistered/stale FCM tokens
  const staleByUid = new Map();
  response.responses.forEach((res, idx) => {
    if (!res.success && res.error?.code === 'messaging/registration-token-not-registered') {
      const badToken = tokens[idx];
      const owner = tokenOwners.get(badToken);
      if (owner) {
        if (!staleByUid.has(owner)) staleByUid.set(owner, []);
        staleByUid.get(owner).push(badToken);
      }
    }
  });

  for (const [uid, badTokens] of staleByUid.entries()) {
    await db.collection('users').doc(uid).update({
      fcmTokens: admin.firestore.FieldValue.arrayRemove(...badTokens),
    });
  }
}

async function processEquipmentLifecycle(nowMs) {
  const nowTs = admin.firestore.Timestamp.fromMillis(nowMs);
  const soonTs = admin.firestore.Timestamp.fromMillis(nowMs + 30 * 60 * 1000);

  // 1. Expire reservations past collectionDeadlineAt
  const expiredSnap = await db
    .collectionGroup('transactions')
    .where('status', '==', 'reserved')
    .where('collectionDeadlineAt', '<', nowTs)
    .limit(200)
    .get();

  for (const doc of expiredSnap.docs) {
    const tx = doc.data();
    const equipmentId = tx.equipmentId || doc.ref.parent.parent?.id || '';
    if (!dryRun) {
      await doc.ref.update({
        status: 'expired',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
    await dispatchToUsers({
      userIds: [tx.userId],
      prefKey: 'equipment',
      title: 'Reservation Expired',
      body: `Your reservation for ${tx.quantity || 1} unit(s) expired after the collection window.`,
      type: 'equipmentExpired',
      route: equipmentId ? `/equipment/${equipmentId}` : '/equipment/my',
      data: { equipmentId, transactionId: doc.id },
    });
  }

  // 2. Upcoming collection reminders (within next 30 minutes)
  const upcomingCollectSnap = await db
    .collectionGroup('transactions')
    .where('status', '==', 'reserved')
    .where('startAt', '<=', soonTs)
    .where('startAt', '>', nowTs)
    .limit(200)
    .get();

  for (const doc of upcomingCollectSnap.docs) {
    const tx = doc.data();
    if (tx.upcomingCollectionNotifiedAt) continue;
    const equipmentId = tx.equipmentId || doc.ref.parent.parent?.id || '';
    await dispatchToUsers({
      userIds: [tx.userId],
      prefKey: 'equipment',
      title: 'Upcoming Equipment Collection',
      body: `Your reserved equipment (${tx.quantity || 1} unit(s)) is ready for collection soon.`,
      type: 'equipmentUpcomingCollection',
      route: equipmentId ? `/equipment/${equipmentId}` : '/equipment/my',
      data: { equipmentId, transactionId: doc.id },
    });
    if (!dryRun) {
      await doc.ref.update({
        upcomingCollectionNotifiedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }

  // 3. Mark overdue borrowings
  const overdueSnap = await db
    .collectionGroup('transactions')
    .where('status', '==', 'borrowed')
    .where('expectedReturnAt', '<', nowTs)
    .limit(200)
    .get();

  for (const doc of overdueSnap.docs) {
    const tx = doc.data();
    const equipmentId = tx.equipmentId || doc.ref.parent.parent?.id || '';
    if (!dryRun) {
      await doc.ref.update({
        status: 'overdue',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
    await dispatchToUsers({
      userIds: [tx.userId],
      prefKey: 'equipment',
      title: 'Equipment Overdue',
      body: `Borrowed equipment (${tx.quantity || 1} unit(s)) is past its expected return time. Please return it promptly.`,
      type: 'equipmentOverdue',
      route: equipmentId ? `/equipment/${equipmentId}` : '/equipment/my',
      data: { equipmentId, transactionId: doc.id },
    });
  }

  // 4. Upcoming return deadline reminders (within next 30 minutes)
  const upcomingReturnSnap = await db
    .collectionGroup('transactions')
    .where('status', '==', 'borrowed')
    .where('expectedReturnAt', '<=', soonTs)
    .where('expectedReturnAt', '>', nowTs)
    .limit(200)
    .get();

  for (const doc of upcomingReturnSnap.docs) {
    const tx = doc.data();
    if (tx.upcomingReturnNotifiedAt) continue;
    const equipmentId = tx.equipmentId || doc.ref.parent.parent?.id || '';
    await dispatchToUsers({
      userIds: [tx.userId],
      prefKey: 'equipment',
      title: 'Upcoming Return Deadline',
      body: `Please return your borrowed equipment (${tx.quantity || 1} unit(s)) within 30 minutes.`,
      type: 'equipmentUpcomingReturn',
      route: equipmentId ? `/equipment/${equipmentId}` : '/equipment/my',
      data: { equipmentId, transactionId: doc.id },
    });
    if (!dryRun) {
      await doc.ref.update({
        upcomingReturnNotifiedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }
}

async function processUpcomingMatches(nowMs) {
  const nowTs = admin.firestore.Timestamp.fromMillis(nowMs);
  const twoHoursTs = admin.firestore.Timestamp.fromMillis(nowMs + 2 * 60 * 60 * 1000);

  const matchSnap = await db
    .collectionGroup('matches')
    .where('status', 'in', ['scheduled', 'registrationOpen', 'registrationClosed'])
    .where('scheduledDate', '>=', nowTs)
    .where('scheduledDate', '<=', twoHoursTs)
    .limit(100)
    .get();

  for (const doc of matchSnap.docs) {
    const match = doc.data();
    if (match.reminderSentAt) continue;
    const participants = Array.isArray(match.participants) ? match.participants : [];
    await dispatchToUsers({
      userIds: participants,
      prefKey: 'matches',
      title: 'Upcoming Match Reminder',
      body: `${match.matchName || 'Match'} (${match.sportType || 'Sport'}) starts soon at ${match.location || 'venue'}.`,
      type: 'match',
      route: `/games/${doc.id}`,
      data: { matchId: doc.id },
    });
    if (!dryRun) {
      await doc.ref.update({
        reminderSentAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }
}

async function main() {
  const nowMs = Date.now();
  console.log(`Running notification dispatcher at ${new Date(nowMs).toISOString()} (dryRun=${dryRun})`);
  await processEquipmentLifecycle(nowMs);
  await processUpcomingMatches(nowMs);
  console.log('Notification dispatcher run complete.');
}

main().catch((err) => {
  console.error('Notification dispatcher failed:', err);
  process.exit(1);
});
