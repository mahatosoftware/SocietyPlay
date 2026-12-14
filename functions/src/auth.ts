import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { auth, db, enforceRateLimit, validateUsername } from "./utils";

const DEFAULT_NOTIFICATION_PREFS = {
  joinRequests: true,
  invitations: true,
  playGroups: true,
  matches: true,
  purchases: true,
  equipment: true,
};

export const checkUsernameAvailability = onCall(
  { enforceAppCheck: false },
  async (request) => {
    const raw = (request.data?.username as string) ?? "";
    const normalized = validateUsername(raw);
    const snap = await db.collection("usernames").doc(normalized).get();
    return { available: !snap.exists, normalizedUsername: normalized };
  }
);

export const completeRegistration = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const displayName = ((request.data?.displayName as string) ?? "").trim();
    const rawUsername = (request.data?.username as string) ?? "";
    const authProvider = (request.data?.authProvider as string) ?? "password";
    const photoUrl = (request.data?.photoUrl as string) ?? null;

    if (displayName.length < 2 || displayName.length > 80) {
      throw new HttpsError(
        "invalid-argument",
        "Display name must be between 2 and 80 characters."
      );
    }
    const normalizedUsername = validateUsername(rawUsername);
    const userRecord = await auth.getUser(uid);
    const email = (userRecord.email ?? "").toLowerCase();

    await db.runTransaction(async (tx) => {
      const userRef = db.collection("users").doc(uid);
      const usernameRef = db.collection("usernames").doc(normalizedUsername);
      const [userSnap, usernameSnap] = await Promise.all([
        tx.get(userRef),
        tx.get(usernameRef),
      ]);

      if (userSnap.exists) {
        throw new HttpsError("already-exists", "User profile already exists.");
      }
      if (usernameSnap.exists) {
        throw new HttpsError("already-exists", "Username is already taken.");
      }

      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(usernameRef, { userId: uid, createdAt: now });
      tx.set(userRef, {
        userId: uid,
        displayName,
        username: normalizedUsername,
        normalizedUsername,
        email,
        photoUrl: photoUrl ?? userRecord.photoURL ?? null,
        authProvider,
        emailVerified: userRecord.emailVerified,
        phoneNumber: userRecord.phoneNumber ?? null,
        createdAt: now,
        updatedAt: now,
        accountStatus: "active",
        lastActiveCommunityId: null,
        lastActiveCommunityType: null,
        notificationPreferences: DEFAULT_NOTIFICATION_PREFS,
        fcmTokens: [],
      });
    });

    return { success: true, username: normalizedUsername };
  }
);

export const changeUsername = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const newNormalized = validateUsername((request.data?.newUsername as string) ?? "");

    await db.runTransaction(async (tx) => {
      const userRef = db.collection("users").doc(uid);
      const newUsernameRef = db.collection("usernames").doc(newNormalized);
      const [userSnap, newUsernameSnap] = await Promise.all([
        tx.get(userRef),
        tx.get(newUsernameRef),
      ]);
      if (!userSnap.exists) {
        throw new HttpsError("not-found", "User profile not found.");
      }
      const oldNormalized = userSnap.data()!.normalizedUsername as string;
      if (oldNormalized === newNormalized) {
        return;
      }
      if (newUsernameSnap.exists) {
        throw new HttpsError("already-exists", "Username is already taken.");
      }
      if (oldNormalized) {
        tx.delete(db.collection("usernames").doc(oldNormalized));
      }
      const now = admin.firestore.FieldValue.serverTimestamp();
      tx.set(newUsernameRef, { userId: uid, createdAt: now });
      tx.update(userRef, {
        username: newNormalized,
        normalizedUsername: newNormalized,
        updatedAt: now,
      });
    });

    return { success: true, username: newNormalized };
  }
);

export const resolveUsernameForLogin = onCall(
  { enforceAppCheck: false },
  async (request) => {
    const rawUsername = (request.data?.username as string) ?? "";
    const normalized = validateUsername(rawUsername);
    const clientKey = `login_${request.rawRequest.ip ?? "unknown"}_${normalized}`;
    await enforceRateLimit(clientKey, 10, 5 * 60 * 1000);

    const usernameSnap = await db.collection("usernames").doc(normalized).get();
    if (!usernameSnap.exists) {
      throw new HttpsError("not-found", "Invalid username or password.");
    }
    const userId = usernameSnap.data()!.userId as string;
    const userSnap = await db.collection("users").doc(userId).get();
    if (!userSnap.exists) {
      throw new HttpsError("not-found", "Invalid username or password.");
    }
    const userData = userSnap.data()!;
    if (userData.authProvider === "google") {
      throw new HttpsError(
        "failed-precondition",
        "This account uses Google Sign-In. Please continue with Google."
      );
    }
    return { email: userData.email as string };
  }
);

export const requestPasswordResetByUsername = onCall(
  { enforceAppCheck: false },
  async (request) => {
    const identifier = ((request.data?.identifier as string) ?? "").trim().toLowerCase();
    if (!identifier) {
      throw new HttpsError("invalid-argument", "Email or username is required.");
    }
    const clientKey = `reset_${request.rawRequest.ip ?? "unknown"}`;
    await enforceRateLimit(clientKey, 5, 10 * 60 * 1000);

    if (identifier.includes("@")) {
      return { email: identifier, isGoogleOnly: false };
    }

    const normalized = validateUsername(identifier);
    const usernameSnap = await db.collection("usernames").doc(normalized).get();
    if (!usernameSnap.exists) {
      return { email: null, isGoogleOnly: false };
    }
    const userSnap = await db
      .collection("users")
      .doc(usernameSnap.data()!.userId as string)
      .get();
    if (!userSnap.exists) {
      return { email: null, isGoogleOnly: false };
    }
    const data = userSnap.data()!;
    if (data.authProvider === "google") {
      return { email: null, isGoogleOnly: true };
    }
    return { email: data.email as string, isGoogleOnly: false };
  }
);

export const deleteUserAccount = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Authentication required.");
    }
    const uid = request.auth.uid;
    const userRef = db.collection("users").doc(uid);
    const userSnap = await userRef.get();

    if (userSnap.exists) {
      const normalizedUsername = userSnap.data()!.normalizedUsername as string | undefined;
      const membershipsSnap = await userRef.collection("memberships").get();
      const batch = db.batch();
      if (normalizedUsername) {
        batch.delete(db.collection("usernames").doc(normalizedUsername));
      }
      for (const m of membershipsSnap.docs) {
        batch.update(
          db.collection("societies").doc(m.id).collection("members").doc(uid),
          { membershipStatus: "removed" }
        );
        batch.delete(m.ref);
      }
      batch.delete(userRef);
      await batch.commit();
    }

    await auth.deleteUser(uid);
    return { success: true };
  }
);
