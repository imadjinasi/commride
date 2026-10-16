/// Short Rider handle used for invitations, e.g. "@imad".
/// Lowercase letters, digits, '_' and '.', starting with a letter, 3-20 long.
final RegExp _usernamePattern = RegExp(r'^[a-z][a-z0-9_.]{2,19}$');

/// "@Imad" and " imad " both become "imad"; null when not a valid handle.
String? normalizeUsername(String value) {
  final String normalized = value.trim().replaceFirst(RegExp('^@'), '');
  final String lower = normalized.toLowerCase();
  return _usernamePattern.hasMatch(lower) ? lower : null;
}

const String usernameRules =
    '3-20 huruf kecil, angka, "_" atau ".", diawali huruf.';
