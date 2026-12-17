import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:instantgram/core/services/chat_prefs.dart';
import 'package:instantgram/core/services/presence.dart';
import 'package:instantgram/features/auth/presentation/login_screen.dart';
import 'package:instantgram/features/auth/presentation/signup_screen.dart';
import 'package:instantgram/features/auth/presentation/choose_language_screen.dart';
import 'package:instantgram/features/chats/presentation/chats_screen.dart';
import 'package:instantgram/shared/models/post.dart';

void main() {
  setUp(() {SharedPreferences.setMockInitialValues({});ChatPrefs.instance.debugSet(const ChatPrefsData());Presence.instance.show.value=false;});
  testWidgets('login and registration use a readable centered tablet width', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home:LoginScreen()));await tester.pump();
    expect(tester.getSize(find.byKey(const ValueKey('auth-tablet-frame'))).width,560);
    expect(find.text('Log in'),findsWidgets);
    await tester.pumpWidget(const MaterialApp(home:SignupScreen(language:'en')));await tester.pump();
    expect(tester.getSize(find.byKey(const ValueKey('auth-tablet-frame'))).width,560);
    expect(find.text('Create your\naccount.'),findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home:ChooseLanguageScreen()));await tester.pump();
    expect(tester.getSize(find.byKey(const ValueKey('auth-tablet-frame'))).width,560);
    expect(find.byKey(const ValueKey('lang-search')),findsOneWidget);
    // A landscape tablet with the keyboard open still leaves the list usable.
    tester.view.physicalSize=const Size(1000,600);
    tester.view.viewInsets=const FakeViewPadding(bottom:300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'),findsOneWidget);
    expect(tester.takeException(),isNull);
    tester.view.resetViewInsets();
    tester.view.physicalSize=const Size(400,800);await tester.pump();
    expect(find.byKey(const ValueKey('auth-tablet-frame')),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('tablet chats open a selected conversation alongside the list', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final chat=Chat.fromMap('me_bob', {'members':['me','bob'],
      'memberInfo':{'bob':{'username':'bob','photoUrl':''}},'updatedAt':DateTime(2026)});
    Widget screen(bool active)=>MaterialApp(home:Scaffold(body:ChatsScreen(myUid:'me',active:active,
      chats:Stream.value([chat]),debugDetailBuilder:(context,user,close)=>Column(children:[
        Text('Conversation ${user.uid}'),TextButton(onPressed:close,child:const Text('Close detail'))]))));
    await tester.pumpWidget(screen(true));await tester.pump();await tester.pump();
    expect(find.text('Choose a conversation'),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chat-me_bob')));await tester.pump();
    expect(find.byKey(const ValueKey('chat-me_bob')),findsOneWidget);
    expect(find.text('Conversation bob'),findsOneWidget);
    await tester.pumpWidget(screen(false));await tester.pump();
    expect(find.text('Conversation bob'),findsNothing);
    await tester.pumpWidget(screen(true));await tester.pump();
    expect(find.text('Conversation bob'),findsOneWidget);
    await tester.tap(find.text('Close detail'));await tester.pump();
    expect(find.text('Choose a conversation'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
