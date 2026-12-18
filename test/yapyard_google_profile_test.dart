import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instantgram/features/auth/presentation/google_profile_gate.dart';

class FakeUser implements User {
  @override String get uid => 'google-user';
  @override String? get displayName => 'Sam';
  @override String? get email => 'sam@example.test';
  @override dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget screen(Future<int> Function() load) => MaterialApp(home: GoogleProfileGate(
    user: FakeUser(), debugLoad: load, child: const Scaffold(body: Text('Main app'))));

  testWidgets('waits for authoritative profile check before opening app', (tester) async {
    final check = Completer<int>();
    await tester.pumpWidget(screen(() => check.future));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Main app'), findsNothing);
    check.complete(0); await tester.pumpAndSettle();
    expect(find.text('Main app'), findsOneWidget);
  });
  testWidgets('new Google accounts must complete profile', (tester) async {
    await tester.pumpWidget(screen(() async => 1)); await tester.pumpAndSettle();
    expect(find.text('Complete your Yapyard profile'), findsOneWidget);
    expect(find.text('Select date of birth'), findsOneWidget);
    expect(find.text('Select language'), findsOneWidget);
    expect(find.text('Main app'), findsNothing);
    await tester.tap(find.text('Create account')); await tester.pumpAndSettle();
    expect(find.text('Use 3–30 letters, numbers, dots or underscores'), findsOneWidget);
  });
  testWidgets('missing existing profile does not open app or create a profile', (tester) async {
    await tester.pumpWidget(screen(() async => 2)); await tester.pumpAndSettle();
    expect(find.textContaining('no new profile was created'), findsOneWidget);
    expect(find.text('Main app'), findsNothing);
    expect(find.text('Create account'), findsNothing);
  });
  testWidgets('offline or read errors offer retry instead of profile creation', (tester) async {
    var tries = 0;
    await tester.pumpWidget(screen(() async { if (++tries == 1) throw Exception('offline'); return 0; }));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not check your profile'), findsOneWidget);
    await tester.tap(find.text('Try again')); await tester.pumpAndSettle();
    expect(find.text('Main app'), findsOneWidget);
  });
}
