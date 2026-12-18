import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/constants/languages.dart';
import '../../../core/services/app_settings.dart';
import '../../../shared/widgets/language_picker.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/hi_text_check.dart';
import '../../profile/data/user_repository.dart';
import '../data/auth_service.dart';
import '../data/google_auth_flow.dart';
import 'auth_tablet_frame.dart';

/// Never infer that an absent/cached profile is a new account. Only a fresh
/// Google Firebase account explicitly marked during sign-in may be onboarded.
class GoogleProfileGate extends StatefulWidget {
  const GoogleProfileGate({super.key, required this.user, required this.child, this.debugLoad});
  final User user;
  final Widget child;
  @visibleForTesting
  final Future<int> Function()? debugLoad;
  @override
  State<GoogleProfileGate> createState() => _GoogleProfileGateState();
}

class _GoogleProfileGateState extends State<GoogleProfileGate> {
  late Future<int> _check;
  @override
  void initState() { super.initState(); _check = _load(); }
  Future<int> _load() async {
    if (widget.debugLoad != null) return widget.debugLoad!();
    await GoogleAuthFlow.instance.waitForSignIn();
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.user.uid)
        .get(const GetOptions(source: Source.server));
    if (doc.exists) {
      await GoogleAuthFlow.instance.completed(widget.user.uid);
      return 0;
    }
    return await GoogleAuthFlow.instance.canCompleteProfile(widget.user.uid) ? 1 : 2;
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<int>(future: _check, builder: (context, snap) {
    if (snap.connectionState != ConnectionState.done) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (snap.hasError) {
      return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Could not check your profile. Check your connection.'),
        TextButton(onPressed: () => setState(() { _check = _load(); }), child: const Text('Try again')),
        TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out')),
      ])));
    }
    if (snap.data == 0) return widget.child;
    if (snap.data == 2) {
      return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(24), child: Text(
          'Your Yapyard profile could not be found. Please contact support; no new profile was created.', textAlign: TextAlign.center)),
        TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out')),
      ])));
    }
    return _GoogleProfileForm(user: widget.user, onComplete: () => setState(() { _check = _load(); }));
  });
}

class _GoogleProfileForm extends StatefulWidget {
  const _GoogleProfileForm({required this.user, required this.onComplete});
  final User user;
  final VoidCallback onComplete;
  @override
  State<_GoogleProfileForm> createState() => _GoogleProfileFormState();
}

class _GoogleProfileFormState extends State<_GoogleProfileForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  DateTime? _dob;
  String _language = '';
  bool _busy = false;
  @override
  void initState() { super.initState(); _name.text = widget.user.displayName ?? ''; }
  @override
  void dispose() { _name.dispose(); _username.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_dob == null || ageOn(_dob!, DateTime.now()) < kMinAge) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose your date of birth. You must be at least 13.')));
      return;
    }
    if (_language.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose your language.')));
      return;
    }
    if (!await hiTextOk(context, [_name.text, _username.text]) || !mounted) return;
    setState(() => _busy = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.uid != widget.user.uid || !user.emailVerified || user.email == null) {
        throw const AuthFailure('Your Google email could not be verified. Please sign in again.');
      }
      final uname = _username.text.trim().toLowerCase();
      final db = FirebaseFirestore.instance;
      final ref = db.collection('users').doc(user.uid);
      final unameRef = db.collection('usernames').doc(uname);
      await db.runTransaction((tx) async {
        final existing = await tx.get(ref);
        if (existing.exists) return; // Never overwrite an existing profile.
        final reserved = await tx.get(unameRef);
        if (reserved.exists) throw const AuthFailure('That username is taken.');
        tx.set(unameRef, {'uid': user.uid, 'email': user.email!});
        tx.set(ref, UserProfile(uid: user.uid, name: _name.text.trim(), username: uname,
          email: user.email!, language: _language).toNewUserMap());
        tx.set(ref.collection('private').doc('info'), {
          'birthDate': formatBirthDate(_dob!), 'updatedAt': FieldValue.serverTimestamp(),
        });
      });
      await GoogleAuthFlow.instance.completed(user.uid);
      await AppSettings.instance.setLanguage(_language);
      if (mounted) widget.onComplete();
    } on AuthFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not create your profile. Please try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: AuthTabletFrame(child: SafeArea(
    child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Form(key: _form, child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Complete your Yapyard profile', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text('Signed in as ${widget.user.email ?? 'Google user'}'),
        const SizedBox(height: 20),
        TextFormField(controller: _name, maxLength: 60, decoration: const InputDecoration(labelText: 'Name'),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null),
        TextFormField(controller: _username, maxLength: 30, autocorrect: false,
          decoration: const InputDecoration(labelText: 'Username'),
          validator: (v) => AuthService.usernamePattern.hasMatch((v ?? '').trim().toLowerCase())
            ? null : 'Use 3–30 letters, numbers, dots or underscores'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: _busy ? null : () async {
          final now = DateTime.now();
          final d = await showDatePicker(context: context, initialDate: _dob ?? DateTime(now.year - 18, now.month, now.day),
            firstDate: DateTime(1900), lastDate: now);
          if (d != null && mounted) setState(() => _dob = d);
        }, child: Text(_dob == null ? 'Select date of birth' : 'Date of birth: ${formatBirthDate(_dob!)}')),
        OutlinedButton(onPressed: _busy ? null : () async {
          final language = await showLanguagePicker(context, current: _language);
          if (language != null && mounted) setState(() => _language = language);
        }, child: Text(_language.isEmpty ? 'Select language' : (languageByCode(_language)?.label ?? _language))),
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : _save, style: FilledButton.styleFrom(backgroundColor: AppColors.lime, foregroundColor: Colors.black),
          child: Text(_busy ? 'Creating profile…' : 'Create account')),
        TextButton(onPressed: _busy ? null : () => FirebaseAuth.instance.signOut(), child: const Text('Cancel and sign out')),
      ],
    ))),
  )));
}
