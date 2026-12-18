import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:instantgram/features/shell/main_shell.dart';
import 'package:instantgram/features/shell/widgets/floating_nav_bar.dart';
import 'package:instantgram/features/search/presentation/explore_screen.dart';
import 'package:instantgram/shared/widgets/tablet_frame.dart';

void main() {
  const items = [
    NavItem('Discover', Icons.home_outlined, Icons.home),
    NavItem('Explore', Icons.search, Icons.search),
    NavItem('Chats', Icons.chat_outlined, Icons.chat),
  ];
  test('Explore uses more columns only on wider screens', () {
    expect(exploreColumnCount(400), 2);
    expect(exploreColumnCount(620), 3);
    expect(exploreColumnCount(900), 4);
    expect(exploreColumnCount(1200), 5);
  });
  testWidgets('phones use bottom bar; tablets use the same floating design vertically', (tester) async {
    var selected = -1;
    var creates = 0;
    Widget screen() => MaterialApp(
      builder: (context, child) => TabletFrame(child: child!),
      home: AdaptiveNavigationShell(
        items: items,
        currentIndex: 0,
        onTap: (index) => selected = index,
        onCreate: () => creates++,
        child: const SizedBox.expand(child: Text('Content')),
      ),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    await tester.pumpWidget(screen());
    expect(find.byType(FloatingNavBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    tester.view.physicalSize = const Size(800, 1280);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingSideNavBar), findsOneWidget);
    expect(tester.getSize(find.byType(FloatingSideNavBar)).width, 152);
    expect(find.byType(FloatingNavBar), findsNothing);
    tester.view.physicalSize = const Size(1000, 800);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingSideNavBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await tester.tap(find.byIcon(Icons.chat_outlined).first);
    expect(selected, 2);
    await tester.tap(find.bySemanticsLabel('Create'));
    expect(creates, 1);
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingSideNavBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.getTopLeft(find.byKey(const ValueKey('floating-side-pill'))).dx,
        lessThan(tester.getTopLeft(find.text('Content')).dx));
    tester.view.physicalSize = const Size(1000, 600);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingSideNavBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
