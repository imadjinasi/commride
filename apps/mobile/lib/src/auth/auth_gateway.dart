class AuthUser {
  const AuthUser({required this.id, this.email});

  final String id;
  final String? email;
}

/// Why an email/password action failed, independent of the auth provider.
enum AuthFailureReason {
  emailAlreadyInUse,
  invalidEmail,
  weakPassword,
  wrongCredentials,
  tooManyRequests,
  network,

  /// The Rider closed the Google account picker.
  cancelled,

  /// Google sign-in is not set up for this build (Firebase provider or
  /// signing-key fingerprint missing).
  googleNotConfigured,

  /// The email already has a CommRide account with another sign-in method.
  accountExistsWithOtherMethod,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.reason);

  final AuthFailureReason reason;

  @override
  String toString() => 'AuthFailure(${reason.name})';
}

abstract interface class AuthGateway {
  Stream<AuthUser?> authStateChanges();

  Future<void> signIn({required String email, required String password});

  Future<void> createAccount({required String email, required String password});

  Future<void> signOut();

  Future<String> idToken();
}

/// One-tap sign-in with a Google account.
abstract interface class GoogleAuthGateway {
  /// Throws [AuthFailure]; [AuthFailureReason.cancelled] when the Rider
  /// closes the account picker.
  Future<void> signInWithGoogle();
}

/// Deleting the login account needs a recent sign-in, so the Rider confirms
/// with their password or, for Google accounts, with Google.
abstract interface class AccountDeletionAuthGateway {
  /// Whether the signed-in account has a password to confirm with.
  bool get signedInWithPassword;

  /// Throws [AuthFailure] (for example [AuthFailureReason.wrongCredentials]).
  Future<void> reauthenticate({required String password});

  /// Confirms a Google account by picking it again.
  Future<void> reauthenticateWithGoogle();

  /// Deletes the signed-in login account; this also signs the user out.
  Future<void> deleteSignedInAccount();
}

abstract interface class PasswordResetAuthGateway {
  Future<void> sendPasswordResetEmail({required String email});
}
