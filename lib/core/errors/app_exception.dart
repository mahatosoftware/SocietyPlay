import 'package:firebase_auth/firebase_auth.dart';

class AppException implements Exception {
  AppException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

class ExceptionMapper {
  ExceptionMapper._();

  static AppException map(Object error) {
    if (error is AppException) return error;

    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return AppException('Invalid credentials. Please check and try again.', code: error.code);
        case 'email-already-in-use':
          return AppException('An account with this email already exists.', code: error.code);
        case 'weak-password':
          return AppException('Password is too weak. Use at least 8 characters with letters and numbers.', code: error.code);
        case 'too-many-requests':
          return AppException('Too many attempts. Please wait a moment and try again.', code: error.code);
        case 'requires-recent-login':
          return AppException('Please sign in again before performing this sensitive action.', code: error.code);
        case 'network-request-failed':
          return AppException('Network error. Check your internet connection.', code: error.code);
        default:
          return AppException(error.message ?? 'Authentication failed.', code: error.code);
      }
    }

    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return AppException('You do not have permission to perform this action.', code: error.code);
      }
      return AppException(error.message ?? 'Database operation failed.', code: error.code);
    }

    return AppException(error.toString());
  }
}
