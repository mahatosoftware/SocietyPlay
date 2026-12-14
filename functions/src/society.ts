import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { assertCommunityRole, db, generateCommunityCode } from "./utils";

const DEFAULT_SETTINGS = {
  membersCanCreateGroups: true,
  membersCanCreatePurchases: true,
  activitiesRequireApproval: false,
  guestsAllowed: false,
  memberCountPublic: true,
};

export const createCommunity = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const data = request.data ?? {};
    const name = ((data.name as string) ?? "").trim();
    const communityType = (data.communityType as string) ?? "residentialSociety";
    const societyType = (data.societyType as string) ?? "apartmentSociety";
    const address = ((data.address as string) ?? "").trim();
    const locality = ((data.locality as string) ?? "").trim();
    const city = ((data.city as string) ?? "").trim();
    const state = ((data.state as string) ?? "").trim();
    const country = ((data.country as string) ?? "India").trim();
    const description = ((data.description as string) ?? "").trim();
    const logoUrl = (data.logoUrl as string) ?? null;
    const blocks = Array.isArray(data.blocks)
      ? (data.blocks as string[]).map((b) => b.trim()).filter(Boolean)
      : [];

    if (name.length < 3 || name.length > 100) {
      throw new HttpsError("invalid-argument", "Community name must be 3-100 characters.");
    }
    if (!city) {
      throw new HttpsError("invalid-argument", "City is required.");
    }

    const userSnap = await db.collection("users").doc(uid).get();
    if (!userSnap.exists) {
      throw new HttpsError("failed-precondition", "Complete your profile before creating a community.");
    }
    const userData = userSnap.data()!;

    // Generate unique code
    let code = generateCommunityCode(name);
    for (let i = 0; i < 5; i++) {
      const existing = await db
        .collection("societies")
        .where("code", "==", code)
        .limit(1)
        .get();
      if (existing.empty) break;
      code = generateCommunityCode(name);
    }

    const societyRef = db.collection("societies").doc();
    const communityId = societyRef.id;
    const now = admin.firestore.FieldValue.serverTimestamp();

    const batch = db.batch();
    batch.set(societyRef, {
      communityId,
      name,
      normalizedName: name.toLowerCase(),
      code,
      address,
      locality,
      city,
      state,
      country,
      logoUrl,
      description,
      communityType,
      societyType,
      status: communityType === "privateCommunity" ? "verified" : "unverified",
      ownerId: uid,
      approvalMode: "adminApproval",
      memberCount: 1,
      blocks,
      settings: DEFAULT_SETTINGS,
      createdAt: now,
      updatedAt: now,
    });

    batch.set(societyRef.collection("members").doc(uid), {
      userId: uid,
      displayName: userData.displayName,
      username: userData.username,
      photoUrl: userData.photoUrl ?? null,
      role: "owner",
      membershipStatus: "active",
      block: blocks[0] ?? "",
      flatNumber: "",
      memberType: "resident",
      joinedAt: now,
      approvedBy: uid,
      approvedAt: now,
    });

    batch.set(db.collection("users").doc(uid).collection("memberships").doc(communityId), {
      communityId,
      communityName: name,
      communityType,
      role: "owner",
      membershipStatus: "active",
      logoUrl,
      joinedAt: now,
    });

    batch.update(db.collection("users").doc(uid), {
      lastActiveCommunityId: communityId,
      lastActiveCommunityType: communityType,
      updatedAt: now,
    });

    await batch.commit();
    return { communityId, code };
  }
);

export const submitJoinRequest = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const requestedBlock = ((request.data?.block as string) ?? "").trim();
    const flatNumber = ((request.data?.flatNumber as string) ?? "").trim();
    const memberType = (request.data?.memberType as string) ?? "resident";
    const invitationSource = (request.data?.invitationSource as string) ?? "search";

    if (!communityId) {
      throw new HttpsError("invalid-argument", "Community ID is required.");
    }

    const [societySnap, userSnap, memberSnap, existingReqSnap] = await Promise.all([
      db.collection("societies").doc(communityId).get(),
      db.collection("users").doc(uid).get(),
      db.collection("societies").doc(communityId).collection("members").doc(uid).get(),
      db
        .collection("societies")
        .doc(communityId)
        .collection("joinRequests")
        .where("userId", "==", uid)
        .where("status", "==", "pending")
        .limit(1)
        .get(),
    ]);

    if (!societySnap.exists) {
      throw new HttpsError("not-found", "Community not found.");
    }
    if (!userSnap.exists) {
      throw new HttpsError("failed-precondition", "Complete your profile first.");
    }
    if (memberSnap.exists && memberSnap.data()!.membershipStatus === "active") {
      throw new HttpsError("already-exists", "You are already an active member.");
    }
    if (!existingReqSnap.empty) {
      throw new HttpsError("already-exists", "You already have a pending join request.");
    }

    const society = societySnap.data()!;
    if (society.approvalMode === "inviteOnly" && invitationSource === "search") {
      throw new HttpsError("permission-denied", "This community is invite-only.");
    }

    const userData = userSnap.data()!;
    const now = admin.firestore.FieldValue.serverTimestamp();

    // Open joining mode immediately activates membership
    if (society.approvalMode === "open") {
      const batch = db.batch();
      batch.set(db.collection("societies").doc(communityId).collection("members").doc(uid), {
        userId: uid,
        displayName: userData.displayName,
        username: userData.username,
        photoUrl: userData.photoUrl ?? null,
        role: "member",
        membershipStatus: "active",
        block: requestedBlock,
        flatNumber,
        memberType,
        joinedAt: now,
        approvedBy: "system_open_join",
        approvedAt: now,
      });
      batch.set(db.collection("users").doc(uid).collection("memberships").doc(communityId), {
        communityId,
        communityName: society.name,
        communityType: society.communityType,
        role: "member",
        membershipStatus: "active",
        logoUrl: society.logoUrl ?? null,
        joinedAt: now,
      });
      batch.update(db.collection("societies").doc(communityId), {
        memberCount: admin.firestore.FieldValue.increment(1),
      });
      await batch.commit();
      return { status: "approved" };
    }

    const reqRef = db.collection("societies").doc(communityId).collection("joinRequests").doc();
    await reqRef.set({
      requestId: reqRef.id,
      userId: uid,
      displayName: userData.displayName,
      username: userData.username,
      photoUrl: userData.photoUrl ?? null,
      requestedBlock,
      flatNumber,
      memberType,
      invitationSource,
      status: "pending",
      requestedAt: now,
      reviewedBy: null,
      reviewedAt: null,
      rejectionReason: null,
    });

    return { status: "pending", requestId: reqRef.id };
  }
);

export const reviewJoinRequest = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const reviewerId = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const requestId = (request.data?.requestId as string) ?? "";
    const decision = (request.data?.decision as string) ?? "";
    const rejectionReason = ((request.data?.rejectionReason as string) ?? "").trim();

    if (!["approved", "rejected"].includes(decision)) {
      throw new HttpsError("invalid-argument", "Decision must be approved or rejected.");
    }

    await assertCommunityRole(communityId, reviewerId, ["owner", "admin"]);

    const societyRef = db.collection("societies").doc(communityId);
    const reqRef = societyRef.collection("joinRequests").doc(requestId);

    await db.runTransaction(async (tx) => {
      const [societySnap, reqSnap] = await Promise.all([
        tx.get(societyRef),
        tx.get(reqRef),
      ]);
      if (!societySnap.exists || !reqSnap.exists) {
        throw new HttpsError("not-found", "Join request or community not found.");
      }
      const reqData = reqSnap.data()!;
      if (reqData.status !== "pending") {
        throw new HttpsError("failed-precondition", "Request has already been reviewed.");
      }

      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.update(reqRef, {
        status: decision,
        reviewedBy: reviewerId,
        reviewedAt: now,
        rejectionReason: decision === "rejected" ? rejectionReason || null : null,
      });

      if (decision === "approved") {
        const society = societySnap.data()!;
        const targetUid = reqData.userId as string;
        tx.set(societyRef.collection("members").doc(targetUid), {
          userId: targetUid,
          displayName: reqData.displayName,
          username: reqData.username,
          photoUrl: reqData.photoUrl ?? null,
          role: "member",
          membershipStatus: "active",
          block: reqData.requestedBlock ?? "",
          flatNumber: reqData.flatNumber ?? "",
          memberType: reqData.memberType ?? "resident",
          joinedAt: now,
          approvedBy: reviewerId,
          approvedAt: now,
        });
        tx.set(
          db.collection("users").doc(targetUid).collection("memberships").doc(communityId),
          {
            communityId,
            communityName: society.name,
            communityType: society.communityType,
            role: "member",
            membershipStatus: "active",
            logoUrl: society.logoUrl ?? null,
            joinedAt: now,
          }
        );
        tx.update(societyRef, {
          memberCount: admin.firestore.FieldValue.increment(1),
        });
      }
    });

    return { success: true, decision };
  }
);

export const redeemInvitation = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const invitationId = (request.data?.invitationId as string) ?? "";

    if (!communityId || !invitationId) {
      throw new HttpsError("invalid-argument", "Community and invitation IDs are required.");
    }

    const societyRef = db.collection("societies").doc(communityId);
    const invRef = societyRef.collection("invitations").doc(invitationId);
    const userRef = db.collection("users").doc(uid);

    const result = await db.runTransaction(async (tx) => {
      const [societySnap, invSnap, userSnap, memberSnap] = await Promise.all([
        tx.get(societyRef),
        tx.get(invRef),
        tx.get(userRef),
        tx.get(societyRef.collection("members").doc(uid)),
      ]);

      if (!societySnap.exists || !invSnap.exists) {
        throw new HttpsError("not-found", "Invitation not found.");
      }
      if (!userSnap.exists) {
        throw new HttpsError("failed-precondition", "Complete your profile first.");
      }

      const inv = invSnap.data()!;
      if (inv.status !== "active") {
        throw new HttpsError("failed-precondition", "This invitation is no longer active.");
      }
      if (inv.expiresAt && inv.expiresAt.toMillis() < Date.now()) {
        throw new HttpsError("failed-precondition", "This invitation has expired.");
      }
      if (inv.maxUses && inv.currentUses >= inv.maxUses) {
        throw new HttpsError("failed-precondition", "Invitation usage limit reached.");
      }

      const now = admin.firestore.FieldValue.serverTimestamp();
      const society = societySnap.data()!;
      const userData = userSnap.data()!;

      tx.update(invRef, {
        currentUses: admin.firestore.FieldValue.increment(1),
      });

      if (memberSnap.exists && memberSnap.data()!.membershipStatus === "active") {
        return { status: "already_member", communityId };
      }

      if (inv.approvalRequired === true) {
        const reqRef = societyRef.collection("joinRequests").doc();
        tx.set(reqRef, {
          requestId: reqRef.id,
          userId: uid,
          displayName: userData.displayName,
          username: userData.username,
          photoUrl: userData.photoUrl ?? null,
          requestedBlock: "",
          flatNumber: "",
          memberType: "resident",
          invitationSource: `invitation:${invitationId}`,
          status: "pending",
          requestedAt: now,
          reviewedBy: null,
          reviewedAt: null,
          rejectionReason: null,
        });
        return { status: "pending", communityId };
      }

      tx.set(societyRef.collection("members").doc(uid), {
        userId: uid,
        displayName: userData.displayName,
        username: userData.username,
        photoUrl: userData.photoUrl ?? null,
        role: "member",
        membershipStatus: "active",
        block: "",
        flatNumber: "",
        memberType: "resident",
        joinedAt: now,
        approvedBy: `invitation:${invitationId}`,
        approvedAt: now,
      });
      tx.set(userRef.collection("memberships").doc(communityId), {
        communityId,
        communityName: society.name,
        communityType: society.communityType,
        role: "member",
        membershipStatus: "active",
        logoUrl: society.logoUrl ?? null,
        joinedAt: now,
      });
      tx.update(societyRef, {
        memberCount: admin.firestore.FieldValue.increment(1),
      });
      return { status: "approved", communityId };
    });

    return result;
  }
);

export const assignMemberRole = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const actorId = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const targetUserId = (request.data?.targetUserId as string) ?? "";
    const newRole = (request.data?.role as string) ?? "";

    if (!["admin", "sportsCoordinator", "member", "guest"].includes(newRole)) {
      throw new HttpsError("invalid-argument", "Invalid role.");
    }

    const actor = await assertCommunityRole(communityId, actorId, ["owner", "admin"]);
    const targetRef = db
      .collection("societies")
      .doc(communityId)
      .collection("members")
      .doc(targetUserId);
    const targetSnap = await targetRef.get();
    if (!targetSnap.exists) {
      throw new HttpsError("not-found", "Target member not found.");
    }
    const target = targetSnap.data()!;
    if (target.role === "owner") {
      throw new HttpsError("permission-denied", "Cannot change the Owner's role. Use ownership transfer.");
    }
    if (actor.role === "admin" && (newRole === "admin" || target.role === "admin")) {
      throw new HttpsError("permission-denied", "Only the Owner can appoint or demote Admins.");
    }

    const batch = db.batch();
    batch.update(targetRef, { role: newRole });
    batch.update(
      db.collection("users").doc(targetUserId).collection("memberships").doc(communityId),
      { role: newRole }
    );
    await batch.commit();
    return { success: true };
  }
);

export const removeMember = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const actorId = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const targetUserId = (request.data?.targetUserId as string) ?? "";
    const action = (request.data?.action as string) ?? "remove"; // 'remove' | 'suspend'

    const actor = await assertCommunityRole(communityId, actorId, ["owner", "admin"]);
    const societyRef = db.collection("societies").doc(communityId);
    const targetRef = societyRef.collection("members").doc(targetUserId);
    const targetSnap = await targetRef.get();

    if (!targetSnap.exists) {
      throw new HttpsError("not-found", "Member not found.");
    }
    const target = targetSnap.data()!;
    if (target.role === "owner") {
      throw new HttpsError("permission-denied", "The Owner cannot be removed.");
    }
    if (actor.role === "admin" && target.role === "admin") {
      throw new HttpsError("permission-denied", "Admins cannot remove other Admins.");
    }

    const newStatus = action === "suspend" ? "suspended" : "removed";
    const batch = db.batch();
    batch.update(targetRef, { membershipStatus: newStatus });
    batch.delete(
      db.collection("users").doc(targetUserId).collection("memberships").doc(communityId)
    );
    if (target.membershipStatus === "active") {
      batch.update(societyRef, {
        memberCount: admin.firestore.FieldValue.increment(-1),
      });
    }
    await batch.commit();
    return { success: true };
  }
);

export const transferOwnership = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const actorId = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const newOwnerId = (request.data?.newOwnerId as string) ?? "";

    if (!newOwnerId || newOwnerId === actorId) {
      throw new HttpsError("invalid-argument", "Invalid target owner.");
    }

    await assertCommunityRole(communityId, actorId, ["owner"]);

    const societyRef = db.collection("societies").doc(communityId);
    const newOwnerRef = societyRef.collection("members").doc(newOwnerId);
    const newOwnerSnap = await newOwnerRef.get();
    if (!newOwnerSnap.exists || newOwnerSnap.data()!.membershipStatus !== "active") {
      throw new HttpsError("failed-precondition", "New owner must be an active member.");
    }

    const batch = db.batch();
    batch.update(societyRef, {
      ownerId: newOwnerId,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    batch.update(societyRef.collection("members").doc(actorId), { role: "admin" });
    batch.update(newOwnerRef, { role: "owner" });
    batch.update(
      db.collection("users").doc(actorId).collection("memberships").doc(communityId),
      { role: "admin" }
    );
    batch.update(
      db.collection("users").doc(newOwnerId).collection("memberships").doc(communityId),
      { role: "owner" }
    );
    await batch.commit();

    return { success: true };
  }
);
