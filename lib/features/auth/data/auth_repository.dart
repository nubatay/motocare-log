// All Supabase Auth logic lives here.
// Note: The 30-day session rule has been removed. Sessions now stay
// active on the device until the user explicitly signs out.

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A friendly, user-facing error for auth failures.
class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  // ---------------------------------------------------------------
  // Session state
  // ---------------------------------------------------------------
  User? get currentUser => _client.auth.currentUser;
  Session? get currentSession => _client.auth.currentSession;

  // ---------------------------------------------------------------
  // Register
  // ---------------------------------------------------------------
  Future<bool> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password, // do NOT trim — see validators.dart
        data: {'name': name.trim()},
      );
      return response.session != null;
    } on AuthException catch (e, stackTrace) {
      _logAuthError('sign-up', e, stackTrace);
      throw AuthFailure(_friendlySignUpMessage(e));
    } catch (error, stackTrace) {
      _logAuthError('sign-up', error, stackTrace);
      throw const AuthFailure(
        'Could not create your account. Please try again.',
      );
    }
  }

  // ---------------------------------------------------------------
  // Log in
  // ---------------------------------------------------------------
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (e, stackTrace) {
      _logAuthError('sign-in', e, stackTrace);
      throw AuthFailure(_friendlySignInMessage(e));
    } catch (error, stackTrace) {
      _logAuthError('sign-in', error, stackTrace);
      throw const AuthFailure('Could not sign you in. Please try again.');
    }
  }

  // ---------------------------------------------------------------
  // Log out
  // ---------------------------------------------------------------
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      throw const AuthFailure('Could not sign you out. Please try again.');
    }
  }

  // ---------------------------------------------------------------
  // Error mapping
  // ---------------------------------------------------------------
  String _friendlySignUpMessage(AuthException e) {
    final raw = e.message.toLowerCase();
    if (raw.contains('already') || raw.contains('exists')) {
      return 'An account with this email already exists. Try logging in.';
    }
    if (raw.contains('password')) {
      return 'Your password does not meet the requirements.';
    }
    if (raw.contains('rate limit') || raw.contains('too many')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    return 'Could not create your account. Please try again.';
  }

  String _friendlySignInMessage(AuthException e) {
    final raw = e.message.toLowerCase();
    if (raw.contains('email not confirmed')) {
      return 'Please confirm your email before logging in.';
    }
    if (raw.contains('rate limit') || raw.contains('too many')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    if (raw.contains('invalid login credentials') ||
        raw.contains('invalid credentials')) {
      return 'Invalid email or password.';
    }
    return 'Could not sign you in. Please try again.';
  }

  void _logAuthError(String operation, Object error, StackTrace stackTrace) {
    if (kDebugMode) {
      debugPrint('Supabase $operation failed: $error\n$stackTrace');
    }
  }
}
