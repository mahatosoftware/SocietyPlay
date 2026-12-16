import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/errors/app_exception.dart';

class AuthRepository {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(
              serverClientId:
                  '871676763453-6u2vr9qm8brp1kpt30n7veq6i2cpqkto.apps.googleusercontent.com',
            );

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  static const Map<String, bool> _defaultNotificationPrefs = {
    'joinRequests': true,
    'invitations': true,
    'playGroups': true,
    'matches': true,
    'purchases': true,
    'equipment': true,
  };

  Future<bool> checkUsernameAvailability(String username) async {
    try {
      final normalized = username.trim().toLowerCase();
      final doc = await _firestore
          .collection(AppConstants.usernamesCollection)
          .doc(normalized)
          .get();
      return !doc.exists;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<UserCredential> signInWithGoogle({
    bool forceAccountPicker = false,
  }) async {
    try {
      if (forceAccountPicker) {
        await _googleSignIn.signOut();
      }
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw AppException('Google sign-in was cancelled.', code: 'cancelled');
      }
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      return await _auth.signInWithCredential(credential);
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> _createProfileAndReserveUsername({
    required User user,
    required String displayName,
    required String username,
    required String authProvider,
    String? photoUrl,
  }) async {
    final normalized = username.trim().toLowerCase();
    final email = (user.email ?? '').trim().toLowerCase();
    final userRef =
        _firestore.collection(AppConstants.usersCollection).doc(user.uid);
    final usernameRef =
        _firestore.collection(AppConstants.usernamesCollection).doc(normalized);

    await _firestore.runTransaction((tx) async {
      final [userSnap, usernameSnap] = await Future.wait([
        tx.get(userRef),
        tx.get(usernameRef),
      ]);
      if (userSnap.exists) {
        throw AppException('User profile already exists.');
      }
      if (usernameSnap.exists) {
        throw AppException('This username is already taken.');
      }
      final now = FieldValue.serverTimestamp();
      tx.set(usernameRef, {
        'userId': user.uid,
        'email': email,
        'authProvider': authProvider,
        'createdAt': now,
      });
      tx.set(userRef, {
        'userId': user.uid,
        'displayName': displayName.trim(),
        'username': normalized,
        'normalizedUsername': normalized,
        'email': email,
        'photoUrl': photoUrl ?? user.photoURL,
        'authProvider': authProvider,
        'emailVerified': user.emailVerified,
        'phoneNumber': user.phoneNumber,
        'createdAt': now,
        'updatedAt': now,
        'accountStatus': 'active',
        'lastActiveCommunityId': null,
        'lastActiveCommunityType': null,
        'notificationPreferences': _defaultNotificationPrefs,
        'fcmTokens': <String>[],
      });
    });
  }

  Future<UserCredential> registerWithEmail({
    required String fullName,
    required String email,
    required String username,
    required String password,
  }) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final normalizedUsername = username.trim().toLowerCase();

      final available = await checkUsernameAvailability(normalizedUsername);
      if (!available) {
        throw AppException('This username is already taken.');
      }

      final cred = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final user = cred.user;
      if (user == null) {
        throw AppException('Registration failed.');
      }

      try {
        await user.updateDisplayName(fullName.trim());
        await _createProfileAndReserveUsername(
          user: user,
          displayName: fullName,
          username: normalizedUsername,
          authProvider: 'password',
        );
        await user.sendEmailVerification(_actionCodeSettings);
      } catch (e) {
        await user.delete();
        rethrow;
      }

      return cred;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> completeGoogleProfile({
    required String displayName,
    required String username,
    String? photoUrl,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw AppException('Authentication required.');
      }
      await _createProfileAndReserveUsername(
        user: user,
        displayName: displayName,
        username: username,
        authProvider: 'google',
        photoUrl: photoUrl,
      );
      await user.updateDisplayName(displayName.trim());
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<UserCredential> signInWithUsername({
    required String username,
    required String password,
  }) async {
    try {
      final normalized = username.trim().toLowerCase();
      final snap = await _firestore
          .collection(AppConstants.usernamesCollection)
          .doc(normalized)
          .get();
      if (!snap.exists) {
        throw AppException('Invalid username or password.');
      }
      final data = snap.data()!;
      if (data['authProvider'] == 'google') {
        throw AppException(
          'This account uses Google Sign-In. Please continue with Google.',
        );
      }
      final email = data['email'] as String?;
      if (email == null || email.isEmpty) {
        throw AppException('Invalid username or password.');
      }
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  static ActionCodeSettings get _actionCodeSettings => ActionCodeSettings(
        url: AppConstants.baseUrl,
        handleCodeInApp: false,
      );

  Future<void> sendEmailVerification() async {
    try {
      await _auth.currentUser?.sendEmailVerification(_actionCodeSettings);
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<bool> reloadAndCheckEmailVerified() async {
    await _auth.currentUser?.reload();
    return _auth.currentUser?.emailVerified ?? false;
  }

  /// Returns true if the account is Google-only (so UI can inform the user).
  Future<bool> sendPasswordReset(String identifier) async {
    try {
      final trimmed = identifier.trim().toLowerCase();
      if (trimmed.contains('@')) {
        await _auth.sendPasswordResetEmail(
          email: trimmed,
          actionCodeSettings: _actionCodeSettings,
        );
        return false;
      }
      final snap = await _firestore
          .collection(AppConstants.usernamesCollection)
          .doc(trimmed)
          .get();
      if (!snap.exists) {
        return false;
      }
      final data = snap.data()!;
      if (data['authProvider'] == 'google') {
        return true;
      }
      final email = data['email'] as String?;
      if (email != null && email.isNotEmpty) {
        await _auth.sendPasswordResetEmail(
          email: email,
          actionCodeSettings: _actionCodeSettings,
        );
      }
      return false;
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        throw AppException('No authenticated email user found.');
      }
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }

  Future<void> signOut() async {
    await Future.wait([
      _auth.signOut(),
      _googleSignIn.signOut(),
    ]);
  }

  Future<void> deleteAccount() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final userRef =
          _firestore.collection(AppConstants.usersCollection).doc(user.uid);
      final userSnap = await userRef.get();
      if (userSnap.exists) {
        final normalizedUsername =
            userSnap.data()?['normalizedUsername'] as String?;
        final membershipsSnap = await userRef
            .collection(AppConstants.membershipsSubcollection)
            .get();
        final batch = _firestore.batch();
        if (normalizedUsername != null && normalizedUsername.isNotEmpty) {
          batch.delete(
            _firestore
                .collection(AppConstants.usernamesCollection)
                .doc(normalizedUsername),
          );
        }
        for (final m in membershipsSnap.docs) {
          batch.delete(m.reference);
        }
        batch.delete(userRef);
        await batch.commit();
      }
      await user.delete();
      await _googleSignIn.signOut();
    } catch (e) {
      throw ExceptionMapper.map(e);
    }
  }
}
