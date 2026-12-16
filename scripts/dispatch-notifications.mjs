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
 * Parses a match's effective start timestamp in ms by combining `scheduledDate`
 * with `startTime` (e.g. "07:00 AM" or "19:30") when present.
 */
function parseMatchStartMs(scheduledDateTs, startTimeStr) {
  if (!scheduledDateTs?.toDate) return null;
  const base = scheduledDateTs.toDate();
  if (typeof startTimeStr !== 'string' || !startTimeStr.trim()) {
    return base.getTime();
  }
  const match = startTimeStr
    .trim()
    .match(/^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$/i);
  if (!match) return base.getTime();

  let hours = Number(match[1]);
  const minutes = Number(match[2]);
  const meridiem = match[3]?.toUpperCase();
  if (meridiem === 'PM' && hours < 12) hours += 12;
  if (meridiem === 'AM' && hours === 12) hours = 0;

  // Offset IST (+05:30) as default when scheduledDate was saved at local midnight.
  const tzOffsetMinutes = Number(process.env.DEFAULT_TZ_OFFSET_MINUTES ?? 330);
  const localMs = base.getTime() + tzOffsetMinutes * 60 * 1000;
  const localDate = new Date(localMs);
  const utcDayStart = Date.UTC(
    localDate.getUTCFullYear(),
    localDate.getUTCMonth(),
    localDate.getUTCDate(),
    hours,
    minutes,
    0,
    0
  );
  return utcDayStart - tzOffsetMinutes * 60 * 1000;
}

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
    console.log(
      `[DRY_RUN] Would write ${inboxWrites.length} inbox docs and send ${tokens.length} FCM messages for "${title}".`
    );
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

async function getCommunityStaffIds(communityId) {
  if (!communityId) return [];
  const snap = await db
    .collection('societies')
    .doc(communityId)
    .collection('members')
    .where('membershipStatus', '==', 'active')
    .where('role', 'in', ['owner', 'admin', 'sportsCoordinator'])
    .get();
  return snap.docs.map((d) => d.id);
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

  // 3. Mark overdue borrowings and notify borrower + community staff
  const overdueSnap = await db
    .collectionGroup('transactions')
    .where('status', '==', 'borrowed')
    .where('expectedReturnAt', '<', nowTs)
    .limit(200)
    .get();

  for (const doc of overdueSnap.docs) {
    const tx = doc.data();
    const equipmentId = tx.equipmentId || doc.ref.parent.parent?.id || '';
    const communityId = doc.ref.parent.parent?.parent?.parent?.id || '';
    if (!dryRun) {
      await doc.ref.update({
        status: 'overdue',
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
    const staffIds = await getCommunityStaffIds(communityId);
    await dispatchToUsers({
      userIds: [tx.userId, ...staffIds],
      prefKey: 'equipment',
      title: 'Equipment Overdue',
      body: `${tx.displayName || 'A member'}'s borrowed equipment (${tx.quantity || 1} unit(s)) is past its expected return time.`,
      type: 'equipmentOverdue',
      route: equipmentId ? `/equipment/${equipmentId}` : '/equipment/my',
      data: { equipmentId, transactionId: doc.id, communityId },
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
  const twoHoursMs = nowMs + 2 * 60 * 60 * 1000;
  const lookbackTs = admin.firestore.Timestamp.fromMillis(nowMs - 24 * 60 * 60 * 1000);
  const lookaheadTs = admin.firestore.Timestamp.fromMillis(nowMs + 24 * 60 * 60 * 1000);

  const matchSnap = await db
    .collectionGroup('matches')
    .where('status', 'in', ['scheduled', 'registrationOpen', 'registrationClosed'])
    .where('scheduledDate', '>=', lookbackTs)
    .where('scheduledDate', '<=', lookaheadTs)
    .limit(200)
    .get();

  for (const doc of matchSnap.docs) {
    const match = doc.data();
    if (match.reminderSentAt) continue;
    const startMs = parseMatchStartMs(match.scheduledDate, match.startTime);
    if (startMs == null || startMs < nowMs || startMs > twoHoursMs) continue;

    const participants = Array.isArray(match.participants) ? match.participants : [];
    await dispatchToUsers({
      userIds: participants,
      prefKey: 'matches',
      title: 'Upcoming Match Reminder',
      body: `${match.matchName || 'Match'} (${match.sportType || 'Sport'}) starts at ${match.startTime || 'soon'} • ${match.location || 'venue'}.`,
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

async function processGroupBuyDeadlines(nowMs) {
  const nowTs = admin.firestore.Timestamp.fromMillis(nowMs);
  const dayAheadTs = admin.firestore.Timestamp.fromMillis(nowMs + 24 * 60 * 60 * 1000);

  const purchaseSnap = await db
    .collectionGroup('purchases')
    .where('status', 'in', ['open', 'confirmationPending'])
    .where('deadline', '>=', nowTs)
    .where('deadline', '<=', dayAheadTs)
    .limit(100)
    .get();

  for (const doc of purchaseSnap.docs) {
    const purchase = doc.data();
    if (purchase.deadlineReminderSentAt) continue;
    const partsSnap = await doc.ref.collection('participants').get();
    const userIds = partsSnap.docs.map((d) => d.data().userId || d.id);
    if (purchase.createdBy) userIds.push(purchase.createdBy);

    await dispatchToUsers({
      userIds,
      prefKey: 'purchases',
      title: 'Group Buy Deadline Approaching',
      body: `"${purchase.title || 'Group Buy'}" closes within 24 hours.`,
      type: 'purchase',
      route: `/pooling/${doc.id}`,
      data: { purchaseId: doc.id },
    });
    if (!dryRun) {
      await doc.ref.update({
        deadlineReminderSentAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }
}

async function processPendingJoinRequestReminders(nowMs) {
  const dayAgoTs = admin.firestore.Timestamp.fromMillis(nowMs - 24 * 60 * 60 * 1000);

  const reqSnap = await db
    .collectionGroup('joinRequests')
    .where('status', '==', 'pending')
    .where('createdAt', '<=', dayAgoTs)
    .limit(100)
    .get();

  const byCommunity = new Map();
  for (const doc of reqSnap.docs) {
    const req = doc.data();
    if (req.adminReminderSentAt) continue;
    const communityId = doc.ref.parent.parent?.id;
    if (!communityId) continue;
    if (!byCommunity.has(communityId)) byCommunity.set(communityId, []);
    byCommunity.get(communityId).push(doc);
  }

  for (const [communityId, docs] of byCommunity.entries()) {
    const adminsSnap = await db
      .collection('societies')
      .doc(communityId)
      .collection('members')
      .where('membershipStatus', '==', 'active')
      .where('role', 'in', ['owner', 'admin'])
      .get();
    const adminIds = adminsSnap.docs.map((d) => d.id);

    await dispatchToUsers({
      userIds: adminIds,
      prefKey: 'joinRequests',
      title: 'Pending Join Requests',
      body: `${docs.length} member join request(s) have been waiting over 24 hours for review.`,
      type: 'joinRequest',
      route: '/admin/requests',
      data: { communityId },
    });

    if (!dryRun) {
      for (const doc of docs) {
        await doc.ref.update({
          adminReminderSentAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }
    }
  }
}

async function main() {
  const nowMs = Date.now();
  console.log(`Running notification dispatcher at ${new Date(nowMs).toISOString()} (dryRun=${dryRun})`);
  await processEquipmentLifecycle(nowMs);
  await processUpcomingMatches(nowMs);
  await processGroupBuyDeadlines(nowMs);
  await processPendingJoinRequestReminders(nowMs);
  console.log('Notification dispatcher run complete.');
}

main().catch((err) => {
  console.error('Notification dispatcher failed:', err);
  process.exit(1);
});
