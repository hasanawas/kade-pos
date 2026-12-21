import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'repo.dart' show PosException;

/// Signing in with Google, only to save backups in the user's own Google Drive.
/// The web client id comes from the build: --dart-define=GOOGLE_WEB_CLIENT_ID=...
class GoogleAccount {
  static const webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const scopes = ['https://www.googleapis.com/auth/drive.appdata'];

  /// Google sign-in works in the Android app once the app is registered with Google.
  static bool get available => !kIsWeb && webClientId.isNotEmpty;

  static Future<void>? _init;
  static Future<void> _ready() => _init ??= GoogleSignIn.instance.initialize(serverClientId: webClientId);

  static GoogleSignInAccount? _account;
  static String? _token;

  /// Shows Google's account picker. Returns the email address.
  static Future<String> signIn() async {
    if (!available) throw PosException('Google sign-in is only in the Android app');
    await _ready();
    try {
      _account = await GoogleSignIn.instance.authenticate();
      _token = (await _account!.authorizationClient.authorizeScopes(scopes)).accessToken;
      return _account!.email;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw PosException('Sign-in was cancelled');
      throw PosException('Google sign-in failed: ${e.description ?? e.code.name}');
    }
  }

  /// Signs in again without asking, when the app starts. Returns the email, or null.
  static Future<String?> resume() async {
    if (!available) return null;
    await _ready();
    try {
      _account = await GoogleSignIn.instance.attemptLightweightAuthentication();
      return _account?.email;
    } catch (_) {
      return null;
    }
  }

  /// An access token for Drive. Asks Google for a fresh one when needed.
  static Future<String> token({bool refresh = false}) async {
    if (_token != null && !refresh) return _token!;
    await _ready();
    final client = _account?.authorizationClient ?? GoogleSignIn.instance.authorizationClient;
    final a = await client.authorizationForScopes(scopes) ?? await client.authorizeScopes(scopes);
    return _token = a.accessToken;
  }

  /// Google tokens last about an hour. Forget the old one so the next call gets a new one.
  static Future<void> dropToken() async {
    final t = _token;
    _token = null;
    if (t != null) {
      try {
        await GoogleSignIn.instance.authorizationClient.clearAuthorizationToken(accessToken: t);
      } catch (_) {}
    }
  }

  static Future<void> signOut() async {
    _token = null;
    _account = null;
    if (!available) return;
    await _ready();
    await GoogleSignIn.instance.disconnect();
  }
}
