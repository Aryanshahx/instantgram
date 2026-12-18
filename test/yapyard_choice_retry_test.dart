import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:instantgram/core/services/account_family.dart';
import 'package:instantgram/features/settings/presentation/accounts_screen.dart';

void main() {
  testWidgets('account list failures preserve the choice for retry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final fam = AccountFamily.instance;
    final old = fam.call;
    addTearDown(() { fam.call = old; fam.resetLogin(); });
    fam.askAfterLogin = true;
    fam.wantUid = '';
    fam.call = (_) async => throw Exception('offline');
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c; return const Scaffold();
    })));
    await tester.runAsync(() async {
      await expectLater(afterLoginChoice(ctx, 'owner', rethrowRefreshError: true), throwsException);
    });
    expect(fam.askAfterLogin, isTrue);
    expect(fam.wantUid, isEmpty);
    var chose = false;
    fam.call = (_) async => {'accounts': [
      {'uid': 'owner', 'username': 'first'}, {'uid': 'other', 'username': 'second'}
    ]};
    await tester.runAsync(() => afterLoginChoice(ctx, 'owner', rethrowRefreshError: true, choose: (list) async {
      chose = true; expect(list.length, 2); return 'owner';
    }));
    expect(chose, isTrue);
    expect(fam.askAfterLogin, isFalse);
  });
}
