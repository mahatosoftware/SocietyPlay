import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { assertCommunityRole, db } from "./utils";

export const confirmContributionPayment = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const actorId = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const purchaseId = (request.data?.purchaseId as string) ?? "";
    const targetUserId = (request.data?.targetUserId as string) ?? "";
    const paidAmount = Number(request.data?.paidAmount ?? 0);
    const expectedAmount = Number(request.data?.expectedAmount ?? paidAmount);
    const paymentMethod = ((request.data?.paymentMethod as string) ?? "UPI/Cash").trim();
    const transactionReference = ((request.data?.transactionReference as string) ?? "").trim();

    if (paidAmount < 0 || expectedAmount < 0) {
      throw new HttpsError("invalid-argument", "Amounts cannot be negative.");
    }

    const actor = await assertCommunityRole(communityId, actorId, [
      "owner",
      "admin",
      "sportsCoordinator",
      "member",
    ]);

    const purchaseRef = db
      .collection("societies")
      .doc(communityId)
      .collection("purchases")
      .doc(purchaseId);

    await db.runTransaction(async (tx) => {
      const purchaseSnap = await tx.get(purchaseRef);
      if (!purchaseSnap.exists) {
        throw new HttpsError("not-found", "Group purchase not found.");
      }
      const purchase = purchaseSnap.data()!;
      const isPrivileged =
        ["owner", "admin", "sportsCoordinator"].includes(actor.role) ||
        purchase.createdBy === actorId;
      if (!isPrivileged) {
        throw new HttpsError(
          "permission-denied",
          "Only the purchase creator or community admins can confirm payments."
        );
      }

      const targetMemberSnap = await tx.get(
        db.collection("societies").doc(communityId).collection("members").doc(targetUserId)
      );
      if (!targetMemberSnap.exists) {
        throw new HttpsError("not-found", "Target member not found.");
      }

      const contribRef = purchaseRef.collection("contributions").doc(targetUserId);
      const prevSnap = await tx.get(contribRef);
      const prevPaid = prevSnap.exists ? Number(prevSnap.data()!.paidAmount ?? 0) : 0;

      let paymentStatus = "pending";
      if (paidAmount >= expectedAmount && paidAmount > 0) {
        paymentStatus = "paid";
      } else if (paidAmount > 0) {
        paymentStatus = "partiallyPaid";
      }

      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(
        contribRef,
        {
          userId: targetUserId,
          displayName: targetMemberSnap.data()!.displayName,
          expectedAmount,
          paidAmount,
          paymentStatus,
          paymentMethod,
          transactionReference: transactionReference || null,
          confirmedBy: actorId,
          paidAt: paidAmount > 0 ? now : null,
          updatedAt: now,
        },
        { merge: true }
      );

      const delta = paidAmount - prevPaid;
      tx.update(purchaseRef, {
        collectedAmount: admin.firestore.FieldValue.increment(delta),
        participants: admin.firestore.FieldValue.arrayUnion(targetUserId),
      });
    });

    return { success: true };
  }
);

export const closePurchase = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const actorId = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const purchaseId = (request.data?.purchaseId as string) ?? "";
    const status = (request.data?.status as string) ?? "closed";

    if (!["closed", "cancelled"].includes(status)) {
      throw new HttpsError("invalid-argument", "Invalid status.");
    }

    const actor = await assertCommunityRole(communityId, actorId, [
      "owner",
      "admin",
      "sportsCoordinator",
      "member",
    ]);

    const purchaseRef = db
      .collection("societies")
      .doc(communityId)
      .collection("purchases")
      .doc(purchaseId);
    const snap = await purchaseRef.get();
    if (!snap.exists) {
      throw new HttpsError("not-found", "Purchase not found.");
    }
    if (
      snap.data()!.createdBy !== actorId &&
      !["owner", "admin", "sportsCoordinator"].includes(actor.role)
    ) {
      throw new HttpsError("permission-denied", "Not authorized to close this purchase.");
    }

    await purchaseRef.update({ status });
    return { success: true };
  }
);

export const reserveOrBorrowEquipment = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const equipmentId = (request.data?.equipmentId as string) ?? "";
    const transactionType = (request.data?.transactionType as string) ?? "reserve";
    const quantity = Number(request.data?.quantity ?? 1);
    const reservedFromMs = Number(request.data?.reservedFromMs ?? Date.now());
    const reservedUntilMs = Number(request.data?.reservedUntilMs ?? Date.now() + 3600000);
    const notes = ((request.data?.notes as string) ?? "").trim();

    if (!["reserve", "borrow"].includes(transactionType) || quantity < 1) {
      throw new HttpsError("invalid-argument", "Invalid equipment transaction parameters.");
    }

    const member = await assertCommunityRole(communityId, uid, [
      "owner",
      "admin",
      "sportsCoordinator",
      "member",
    ]);

    const equipRef = db
      .collection("societies")
      .doc(communityId)
      .collection("equipment")
      .doc(equipmentId);

    const txId = await db.runTransaction(async (tx) => {
      const equipSnap = await tx.get(equipRef);
      if (!equipSnap.exists) {
        throw new HttpsError("not-found", "Equipment not found.");
      }
      const equip = equipSnap.data()!;
      const activeTxSnap = await tx.get(
        equipRef.collection("transactions").where("status", "==", "active")
      );

      let overlappingQty = 0;
      for (const doc of activeTxSnap.docs) {
        const t = doc.data();
        const from = t.reservedFrom?.toMillis?.() ?? 0;
        const until = t.reservedUntil?.toMillis?.() ?? Number.MAX_SAFE_INTEGER;
        if (reservedFromMs < until && reservedUntilMs > from) {
          overlappingQty += Number(t.quantity ?? 1);
        }
      }

      if (overlappingQty + quantity > Number(equip.quantity ?? 0)) {
        throw new HttpsError(
          "failed-precondition",
          "Equipment is already reserved or borrowed for the selected time window."
        );
      }

      const newTxRef = equipRef.collection("transactions").doc();
      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(newTxRef, {
        transactionId: newTxRef.id,
        userId: uid,
        displayName: member.displayName,
        transactionType,
        quantity,
        reservedFrom: admin.firestore.Timestamp.fromMillis(reservedFromMs),
        reservedUntil: admin.firestore.Timestamp.fromMillis(reservedUntilMs),
        returnedAt: null,
        notes,
        status: "active",
        createdAt: now,
      });

      const newAvailable = Math.max(0, Number(equip.quantity) - (overlappingQty + quantity));
      tx.update(equipRef, {
        availableQuantity: newAvailable,
        status: newAvailable === 0 ? (transactionType === "borrow" ? "borrowed" : "reserved") : "available",
      });

      return newTxRef.id;
    });

    return { transactionId: txId };
  }
);

export const returnEquipment = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const communityId = (request.data?.communityId as string) ?? "";
    const equipmentId = (request.data?.equipmentId as string) ?? "";
    const transactionId = (request.data?.transactionId as string) ?? "";
    const reportDamage = Boolean(request.data?.reportDamage ?? false);
    const notes = ((request.data?.notes as string) ?? "").trim();

    const actor = await assertCommunityRole(communityId, uid, [
      "owner",
      "admin",
      "sportsCoordinator",
      "member",
    ]);

    const equipRef = db
      .collection("societies")
      .doc(communityId)
      .collection("equipment")
      .doc(equipmentId);
    const txRef = equipRef.collection("transactions").doc(transactionId);

    await db.runTransaction(async (tx) => {
      const [equipSnap, txSnap] = await Promise.all([tx.get(equipRef), tx.get(txRef)]);
      if (!equipSnap.exists || !txSnap.exists) {
        throw new HttpsError("not-found", "Equipment or transaction not found.");
      }
      const txData = txSnap.data()!;
      if (
        txData.userId !== uid &&
        !["owner", "admin", "sportsCoordinator"].includes(actor.role)
      ) {
        throw new HttpsError("permission-denied", "Cannot return another member's equipment.");
      }
      if (txData.status !== "active") {
        throw new HttpsError("failed-precondition", "Transaction is already completed.");
      }

      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.update(txRef, {
        status: "completed",
        returnedAt: now,
        notes: notes || txData.notes || "",
      });

      const equip = equipSnap.data()!;
      const restored = Math.min(
        Number(equip.quantity ?? 1),
        Number(equip.availableQuantity ?? 0) + Number(txData.quantity ?? 1)
      );
      tx.update(equipRef, {
        availableQuantity: restored,
        condition: reportDamage ? "damaged" : equip.condition,
        status: reportDamage ? "maintenance" : "available",
      });
    });

    return { success: true };
  }
);
