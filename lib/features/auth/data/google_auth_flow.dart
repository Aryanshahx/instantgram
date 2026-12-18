import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/account_family.dart';
import 'auth_service.dart';

/// The OAuth client ID is public configuration, not a credential or secret.
const _webClientId = '450075121848-a83igbj42b9pbhnpp4qig1t9lj2qup9v.apps.googleusercontent.com';

class GoogleAuthFlow {
  GoogleAuthFlow._();
  static final instance = GoogleAuthFlow._();
  Future<void>? _initialized;
  Completer<void>? _pending;

  Future<void> waitForSignIn() async {
    final pending = _pending;
    if (pending != null) await pending.future;
  }

  static String _key(String uid) => 'google_profile_pending_$uid';
  Future<bool> canCompleteProfile(String uid) async =>
      (await SharedPreferences.getInstance()).getBool(_key(uid)) == true;
  Future<void> completed(String uid) async =>
      (await SharedPreferences.getInstance()).remove(_key(uid));

  /// Returns false if the user cancels. No password or Google token is saved.
  Future<bool> signIn() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw const AuthFailure('Google sign-in is currently available on Android.');
    }
    if (_pending != null) return false;
    final pending = _pending = Completer<void>();
    final family = AccountFamily.instance;
    try {
      _initialized ??= GoogleSignIn.instance.initialize(serverClientId: _webClientId);
      await _initialized;
      final google = await GoogleSignIn.instance.authenticate();
      final token = google.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const AuthFailure('Google did not return an identity token. Try again.');
      }
      family
        ..wantUid = ''
        ..askAfterLogin = true;
      final result = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: token),
      );
      final user = result.user;
      if (user == null) throw const AuthFailure('Could not sign in with Google.');
      if (result.additionalUserInfo?.isNewUser == true) {
        await (await SharedPreferences.getInstance()).setBool(_key(user.uid), true);
      }
      return true;
    } on GoogleSignInException catch (e) {
      family.resetLogin();
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      throw const AuthFailure('Google sign-in failed. Check your connection and try again.');
    } on FirebaseAuthException catch (e) {
      family.resetLogin();
      if (e.code == 'account-exists-with-different-credential') {
        throw const AuthFailure('This email is already used by another sign-in method. Sign in with that method first.');
      }
      throw AuthFailure(e.message ?? 'Could not sign in with Google. Try again.');
    } catch (_) {
      family.resetLogin();
      _initialized = null;
      rethrow;
    } finally {
      pending.complete();
      _pending = null;
    }
  }
}
