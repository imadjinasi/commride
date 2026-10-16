import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_gateway.dart';

class FirebaseAuthGateway
    implements
        AuthGateway,
        PasswordResetAuthGateway,
        AccountDeletionAuthGateway,
        GoogleAuthGateway {
  FirebaseAuthGateway(this._firebaseAuth);

  final FirebaseAuth _firebaseAuth;

  @override
  Stream<AuthUser?> authStateChanges() {
    return _firebaseAuth.authStateChanges().map(_mapUser);
  }

  @override
  Future<void> signIn({required String email, required String password}) {
    return _mapFailure(
      () => _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      ),
    );
  }

  @override
  Future<void> createAccount({
    required String email,
    required String password,
  }) {
    return _mapFailure(
      () => _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      ),
    );
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) {
    return _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> reauthenticate({required String password}) {
    final User? user = _firebaseAuth.currentUser;
    final String? email = user?.email;
    if (user == null || email == null) {
      throw const AuthFailure(AuthFailureReason.unknown);
    }
    return _mapFailure(
      () => user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      ),
    );
  }

  @override
  Future<void> deleteSignedInAccount() {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) {
      return Future<void>.value();
    }
    return _mapFailure(user.delete);
  }

  @override
  Future<void> signInWithGoogle() async {
    final OAuthCredential credential = await _googleCredential();
    await _mapFailure(() => _firebaseAuth.signInWithCredential(credential));
  }

  @override
  bool get signedInWithPassword =>
      _firebaseAuth.currentUser?.providerData.any(
        (UserInfo info) => info.providerId == 'password',
      ) ??
      false;

  @override
  Future<void> reauthenticateWithGoogle() async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) {
      throw const AuthFailure(AuthFailureReason.unknown);
    }
    final OAuthCredential credential = await _googleCredential();
    await _mapFailure(() => user.reauthenticateWithCredential(credential));
  }

  bool _googleReady = false;

  Future<OAuthCredential> _googleCredential() async {
    try {
      if (!_googleReady) {
        // Reads the web client ID that google-services.json provides once
        // Google sign-in is enabled for the Firebase project.
        await GoogleSignIn.instance.initialize();
        _googleReady = true;
      }
      final GoogleSignInAccount account = await GoogleSignIn.instance
          .authenticate();
      final String? idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure(AuthFailureReason.googleNotConfigured);
      }
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (error) {
      throw AuthFailure(switch (error.code) {
        GoogleSignInExceptionCode.canceled => AuthFailureReason.cancelled,
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          AuthFailureReason.googleNotConfigured,
        _ => AuthFailureReason.unknown,
      });
    }
  }

  @override
  Future<void> signOut() async {
    if (_googleReady) {
      // Lets the next Google sign-in offer the account picker again.
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await _firebaseAuth.signOut();
  }

  @override
  Future<String> idToken() async {
    final User? user = _firebaseAuth.currentUser;
    if (user == null) {
      throw StateError('No authenticated Firebase user.');
    }

    final String? token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Firebase did not provide an ID token.');
    }

    return token;
  }

  Future<void> _mapFailure(Future<Object?> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_reasonFor(error.code));
    }
  }

  static AuthFailureReason _reasonFor(String code) {
    return switch (code) {
      'email-already-in-use' => AuthFailureReason.emailAlreadyInUse,
      'invalid-email' => AuthFailureReason.invalidEmail,
      'weak-password' => AuthFailureReason.weakPassword,
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'INVALID_LOGIN_CREDENTIALS' => AuthFailureReason.wrongCredentials,
      'too-many-requests' => AuthFailureReason.tooManyRequests,
      'network-request-failed' => AuthFailureReason.network,
      'account-exists-with-different-credential' =>
        AuthFailureReason.accountExistsWithOtherMethod,
      _ => AuthFailureReason.unknown,
    };
  }

  AuthUser? _mapUser(User? user) {
    if (user == null) {
      return null;
    }

    return AuthUser(id: user.uid, email: user.email);
  }
}
