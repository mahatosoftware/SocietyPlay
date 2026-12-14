import { onDocumentCreated, onDocumentUpdated } from "firebase-functions/v2/firestore";
import { db, messaging } from "./utils";

async function sendToUsers(
  userIds: string[],
  prefKey: string,
  title: string,
  body: string,
  data: Record<string, string>
): Promise<void> {
  if (!userIds.length) return;
  const uniqueIds = Array.from(new Set(userIds));
  const tokens: string[] = [];

  for (const uid of uniqueIds) {
    const userSnap = await db.collection("users").doc(uid).get();
    if (!userSnap.exists) continue;
    const user = userSnap.data()!;
    const prefs = (user.notificationPreferences as Record<string, boolean>) ?? {};
    if (prefs[prefKey] === false) continue;
    const userTokens = (user.fcmTokens as string[]) ?? [];
    tokens.push(...userTokens);
  }

  if (!tokens.length) return;
  await messaging.sendEachForMulticast({
    tokens,
    notification: { title, body },
    data,
  });
}

export const onJoinRequestCreated = onDocumentCreated(
  "societies/{communityId}/joinRequests/{requestId}",
  async (event) => {
    const req = event.data?.data();
    if (!req) return;
    const communityId = event.params.communityId;
    const adminsSnap = await db
      .collection("societies")
      .doc(communityId)
      .collection("members")
      .where("membershipStatus", "==", "active")
      .where("role", "in", ["owner", "admin"])
      .get();

    const adminIds = adminsSnap.docs.map((d) => d.id);
    await sendToUsers(
      adminIds,
      "joinRequests",
      "New Join Request",
      `${req.displayName} requested to join your community.`,
      { type: "joinRequest", communityId }
    );
  }
);

export const onJoinRequestReviewed = onDocumentUpdated(
  "societies/{communityId}/joinRequests/{requestId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after || before.status === after.status) return;
    if (!["approved", "rejected"].includes(after.status)) return;

    const communityId = event.params.communityId;
    const approved = after.status === "approved";
    await sendToUsers(
      [after.userId as string],
      "joinRequests",
      approved ? "Join Request Approved" : "Join Request Rejected",
      approved
        ? "Welcome! Your community membership has been approved."
        : "Your community join request was not approved.",
      { type: "joinRequestResult", communityId, status: after.status }
    );
  }
);

export const onMatchCreated = onDocumentCreated(
  "societies/{communityId}/matches/{matchId}",
  async (event) => {
    const match = event.data?.data();
    if (!match) return;
    const communityId = event.params.communityId;
    const membersSnap = await db
      .collection("societies")
      .doc(communityId)
      .collection("members")
      .where("membershipStatus", "==", "active")
      .limit(100)
      .get();
    const memberIds = membersSnap.docs
      .map((d) => d.id)
      .filter((id) => id !== match.organizerId);

    await sendToUsers(
      memberIds,
      "matches",
      "New Match Scheduled",
      `${match.matchName} (${match.sportType}) at ${match.location}`,
      { type: "match", communityId, matchId: event.params.matchId }
    );
  }
);

export const onPurchaseCreated = onDocumentCreated(
  "societies/{communityId}/purchases/{purchaseId}",
  async (event) => {
    const purchase = event.data?.data();
    if (!purchase) return;
    const communityId = event.params.communityId;
    const membersSnap = await db
      .collection("societies")
      .doc(communityId)
      .collection("members")
      .where("membershipStatus", "==", "active")
      .limit(100)
      .get();
    const memberIds = membersSnap.docs
      .map((d) => d.id)
      .filter((id) => id !== purchase.createdBy);

    await sendToUsers(
      memberIds,
      "purchases",
      "New Group Purchase",
      `${purchase.title} — Target ₹${purchase.targetAmount}`,
      { type: "purchase", communityId, purchaseId: event.params.purchaseId }
    );
  }
);
