import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/data/models/user_profile.dart';

class UserRepository {
  UserRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<UserProfile?> watchProfile(String userId) {
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .snapshots()
        .map((doc) => doc.exists ? UserProfile.fromFirestore(doc) : null);
  }

  Future<UserProfile?> getProfile(String userId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .get();
      return doc.exists ? UserProfile.fromFirestore(doc) : null;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Stream<List<UserMembership>> watchUserMemberships(String userId) {
    return _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .collection(AppConstants.membershipsSubcollection)
        .orderBy('joinedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(UserMembership.fromFirestore).toList());
  }

  Future<void> updateProfile({
    required String userId,
    required String displayName,
    String? photoUrl,
    String? phoneNumber,
  }) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .update({
        'displayName': displayName.trim(),
        'photoUrl': ?photoUrl,
        if (phoneNumber != null) 'phoneNumber': phoneNumber.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> changeUsername({
    required String userId,
    required String newUsername,
  }) async {
    try {
      final newNormalized = newUsername.trim().toLowerCase();
      final userRef =
          _firestore.collection(AppConstants.usersCollection).doc(userId);
      final newUsernameRef = _firestore
          .collection(AppConstants.usernamesCollection)
          .doc(newNormalized);

      await _firestore.runTransaction((tx) async {
        final [userSnap, newUsernameSnap] = await Future.wait([
          tx.get(userRef),
          tx.get(newUsernameRef),
        ]);
        if (!userSnap.exists) {
          throw AppException('User profile not found.');
        }
        final data = userSnap.data()!;
        final oldNormalized = data['normalizedUsername'] as String? ?? '';
        if (oldNormalized == newNormalized) return;
        if (newUsernameSnap.exists) {
          throw AppException('This username is already taken.');
        }
        if (oldNormalized.isNotEmpty) {
          tx.delete(
            _firestore
                .collection(AppConstants.usernamesCollection)
                .doc(oldNormalized),
          );
        }
        final now = FieldValue.serverTimestamp();
        tx.set(newUsernameRef, {
          'userId': userId,
          'email': data['email'] ?? '',
          'authProvider': data['authProvider'] ?? 'password',
          'createdAt': now,
        });
        tx.update(userRef, {
          'username': newNormalized,
          'normalizedUsername': newNormalized,
          'updatedAt': now,
        });
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> updateNotificationPreferences(
    String userId,
    NotificationPreferences prefs,
  ) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .update({
        'notificationPreferences': prefs.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> setLastActiveCommunity({
    required String userId,
    required String? communityId,
    required String? communityType,
  }) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(userId)
          .update({
        'lastActiveCommunityId': communityId,
        'lastActiveCommunityType': communityType,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }
}
