import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instantgram/shared/models/user_profile.dart';
import 'package:instantgram/shared/widgets/suggested_accounts.dart';
import 'package:instantgram/shared/widgets/media_view.dart';

UserProfile person(String id, {String? username}) => UserProfile(
  uid: id, name: id, username: username ?? id,
);

void main() {
  test('suggestions exclude me, followed, blocked and nameless accounts', () {
    final people = [person('me'), person('blocked'), person('followed'),
      person('empty', username: ''), person('real')];
    final result = pickSuggestedAccounts(people, me: 'me',
        blocked: {'blocked'}, following: {'followed'});
    expect(result.map((p) => p.uid), ['real']);
    expect(pickSuggestedAccounts(people, me: '', blocked: {}, following: {}), isEmpty);
  });
  test('suggestions are limited to ten', () {
    final people = List.generate(15, (i) => person('user$i'));
    expect(pickSuggestedAccounts(people, me: 'me', blocked: {}, following: {}).length, 10);
  });
  testWidgets('clip audio label has no pill and uses smaller text', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: MusicChip(name: 'Original audio'),
    )));
    final text = tester.widget<Text>(find.text('Original audio'));
    expect(text.style?.fontSize, 10.5);
    expect(find.descendant(of: find.byType(MusicChip), matching: find.byType(Container)), findsNothing);
  });
}
