import * as admin from "firebase-admin";
import { HttpsError } from "firebase-functions/v2/https";

if (!admin.apps.length) {
  admin.initializeApp();
}

export const db = admin.firestore();
export const auth = admin.auth();
export const messaging = admin.messaging();

export const USERNAME_REGEX = /^[a-z][a-z0-9_]{3,19}$/;

export function normalizeUsername(username: string): string {
  return username.trim().toLowerCase();
}

export function validateUsername(username: string): string {
  const normalized = normalizeUsername(username);
  if (!USERNAME_REGEX.test(normalized)) {
    throw new HttpsError(
      "invalid-argument",
      "Username must be 4-20 characters, start with a letter, and contain only lowercase letters, numbers, and underscores."
    );
  }
  return normalized;
}

export function generateCommunityCode(name: string): string {
  const letters = name
    .replace(/[^a-zA-Z]/g, "")
    .toUpperCase()
    .slice(0, 4)
    .padEnd(4, "X");
  const digits = Math.floor(100 + Math.random() * 900).toString();
  return `${letters}${digits}`;
}

export async function enforceRateLimit(
  key: string,
  maxAttempts: number,
  windowMs: number
): Promise<void> {
  const ref = db.collection("_rateLimits").doc(key);
  const now = Date.now();
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      tx.set(ref, { count: 1, windowStart: now, updatedAt: now });
      return;
    }
    const data = snap.data()!;
    const windowStart = data.windowStart as number;
    const count = data.count as number;
    if (now - windowStart > windowMs) {
      tx.set(ref, { count: 1, windowStart: now, updatedAt: now });
      return;
    }
    if (count >= maxAttempts) {
      throw new HttpsError(
        "resource-exhausted",
        "Too many attempts. Please wait a few minutes and try again."
      );
    }
    tx.update(ref, { count: count + 1, updatedAt: now });
  });
}

export async function assertCommunityRole(
  communityId: string,
  userId: string,
  allowedRoles: string[]
): Promise<admin.firestore.DocumentData> {
  const memberSnap = await db
    .collection("societies")
    .doc(communityId)
    .collection("members")
    .doc(userId)
    .get();
  if (!memberSnap.exists) {
    throw new HttpsError("permission-denied", "You are not a member of this community.");
  }
  const member = memberSnap.data()!;
  if (member.membershipStatus !== "active") {
    throw new HttpsError("permission-denied", "Your membership is not active.");
  }
  if (!allowedRoles.includes(member.role)) {
    throw new HttpsError("permission-denied", "Insufficient permissions for this action.");
  }
  return member;
}
