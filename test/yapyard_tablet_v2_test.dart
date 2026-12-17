import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:instantgram/features/shell/main_shell.dart';
import 'package:instantgram/features/shell/widgets/floating_nav_bar.dart';
import 'package:instantgram/features/shell/widgets/tablet_nav_rail.dart';
import 'package:instantgram/features/reels/presentation/clips_screen.dart';
import 'package:instantgram/features/post/presentation/comments_sheet.dart';
import 'package:instantgram/features/settings/presentation/settings_screen.dart';
import 'package:instantgram/shared/models/post.dart';

Post post() => Post(id:'p',authorId:'a',authorUsername:'author',authorPhotoUrl:'',
  type:Post.photo,mediaUrl:'',mediaKey:'',caption:'',aspectRatio:1,
  likesCount:0,commentsCount:0,repostsCount:0,viewsCount:0,pinned:false,createdAt:DateTime(2026));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const items=[NavItem('Discover',Icons.home_outlined,Icons.home),
    NavItem('Clips',Icons.movie_outlined,Icons.movie),NavItem('Chats',Icons.chat_outlined,Icons.chat)];
  testWidgets('tablet rail remains visible beside an embedded clips screen', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    var selected=-1;var closed=false;
    await tester.pumpWidget(MaterialApp(home:AdaptiveNavigationShell(items:items,currentIndex:1,
      onTap:(i)=>selected=i,onCreate:(){},
      child:ClipsScreen(clips:const [],embedded:true,onClose:()=>closed=true))));
    await tester.pump();
    expect(find.byType(NavigationRail),findsOneWidget);
    expect(find.byType(FloatingNavBar),findsNothing);
    expect(tester.widget<NavigationRail>(find.byType(NavigationRail)).labelType,NavigationRailLabelType.none);
    await tester.tap(find.byTooltip('Back'));await tester.pump();expect(closed,isTrue);
    await tester.tap(find.byIcon(Icons.chat_outlined).first);await tester.pump();expect(selected,2);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('opening tablet clip comments keeps the rail and clip alongside', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home:AdaptiveNavigationShell(items:items,currentIndex:1,
      onTap:(_){},onCreate:(){},child:ClipsScreen(clips:[post()],embedded:true,
        debugPlayerBuilder:(context,clip,open)=>Center(child:TextButton(onPressed:open,child:const Text('Open clip comments'))),
        debugCommentsBuilder:(context,clip,close)=>TextButton(onPressed:close,child:const Text('Close side panel'))))));
    await tester.pump();await tester.tap(find.text('Open clip comments'));await tester.pump();
    expect(find.byType(NavigationRail),findsOneWidget);
    expect(find.byKey(const ValueKey('clips-tablet-comments')),findsOneWidget);
    expect(find.text('Open clip comments'),findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey('clips-tablet-comments'))).dx,
      greaterThan(tester.getTopLeft(find.text('Open clip comments')).dx));
    await tester.tap(find.text('Close side panel'));await tester.pump();
    expect(find.byKey(const ValueKey('clips-tablet-comments')),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('clips opened from another route retain tablet navigation', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() { TabletShellNavigation.select=null; TabletShellNavigation.create=null; });
    var selected=-1;
    TabletShellNavigation.select=(i)=>selected=i;
    TabletShellNavigation.create=(){};
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(
      body:TextButton(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(
        builder:(_)=>const ClipsScreen(clips:[]))),child:const Text('Open clip'))))));
    await tester.tap(find.text('Open clip'));await tester.pumpAndSettle();
    expect(find.byType(NavigationRail),findsOneWidget);
    await tester.tap(find.byIcon(Icons.chat_bubble_outline));await tester.pumpAndSettle();
    expect(selected,3);expect(find.text('Open clip'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('fixed comments panel fills the available height and close works', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    var closed=false;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Align(alignment:Alignment.centerRight,
      child:SizedBox(width:360,height:700,child:CommentsSheet(post:post(),myUid:'me',
        stream:Stream.value(const []),fillAvailable:true,onClose:()=>closed=true))))));
    await tester.pump();
    expect(tester.getSize(find.byType(CommentsSheet)).height,700);
    expect(find.text('No comments yet'),findsOneWidget);
    await tester.tap(find.byTooltip('Close comments'));expect(closed,isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('comments open at the side on wide tablets and as a sheet on phones', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>showComments(context,post(),debugStream:Stream.value(const []),debugMyUid:'me'),
      child:const Text('Open comments'))))));
    await tester.tap(find.text('Open comments'));await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tablet-comments-side-panel')),findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('tablet-comments-side-panel'))).width,420);
    await tester.tap(find.byTooltip('Close comments'));await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tablet-comments-side-panel')),findsNothing);
    tester.view.physicalSize=const Size(400,800);await tester.pumpAndSettle();
    await tester.tap(find.text('Open comments'));await tester.pumpAndSettle();
    expect(find.byType(CommentsPanel),findsOneWidget);
    expect(find.byKey(const ValueKey('tablet-comments-side-panel')),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('settings subpages are constrained on tablet, not phones', (tester) async {
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(1200,800);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home:SettingsTabletFrame(child:Scaffold(
      body:SizedBox.expand(key:ValueKey('settings-content'))))));
    expect(tester.getSize(find.byKey(const ValueKey('settings-content'))).width,760);
    tester.view.physicalSize=const Size(400,800);await tester.pump();
    expect(tester.getSize(find.byKey(const ValueKey('settings-content'))).width,400);
  });
}
