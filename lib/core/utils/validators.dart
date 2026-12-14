class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
  );
  static final RegExp _usernameRegex = RegExp(r'^[a-z][a-z0-9_]{3,19}$');
  static final RegExp _hasLetter = RegExp(r'[a-zA-Z]');
  static final RegExp _hasNumber = RegExp(r'[0-9]');

  static String? fullName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Full name is required';
    if (trimmed.length < 2) return 'Full name must be at least 2 characters';
    if (trimmed.length > 80) return 'Full name must be at most 80 characters';
    return null;
  }

  static String? email(String? value) {
    final trimmed = (value ?? '').trim().toLowerCase();
    if (trimmed.isEmpty) return 'Email address is required';
    if (!_emailRegex.hasMatch(trimmed)) return 'Enter a valid email address';
    return null;
  }

  static String? username(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    if (normalized.isEmpty) return 'Username is required';
    if (normalized.length < 4 || normalized.length > 20) {
      return 'Username must be 4 to 20 characters';
    }
    if (!_usernameRegex.hasMatch(normalized)) {
      return 'Start with a letter; use only lowercase letters, numbers, and _';
    }
    return null;
  }

  static String? password(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) return 'Password is required';
    if (raw.length < 8) return 'Password must be at least 8 characters';
    if (!_hasLetter.hasMatch(raw)) {
      return 'Password must contain at least one letter';
    }
    if (!_hasNumber.hasMatch(raw)) {
      return 'Password must contain at least one number';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if ((value ?? '').isEmpty) return 'Please confirm your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }

  static String? requiredText(String? value, String label, {int minLength = 2}) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return '$label is required';
    if (trimmed.length < minLength) {
      return '$label must be at least $minLength characters';
    }
    return null;
  }

  static String? positiveNumber(String? value, String label) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return '$label is required';
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) return 'Enter a valid $label';
    return null;
  }
}
