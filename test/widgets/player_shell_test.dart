import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_shell.dart';

void main() {
  testWidgets('uses one vertical shell at narrow through wide constraints', (
    tester,
  ) async {
    const widths = <double>[320, 375, 390, 768, 834, 1440];

    for (final width in widths) {
      await tester.pumpWidget(_testApp(width: width));
      await tester.pump();

      expect(find.byKey(PlayerShell.scaffoldKey), findsOneWidget);
      expect(find.byKey(PlayerShell.safeAreaKey), findsOneWidget);
      expect(find.byKey(PlayerShell.columnKey), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('shell-header')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('shell-status')),
        findsOneWidget,
      );
      expect(find.byKey(PlayerShell.trackListRegionKey), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('shell-track-list')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('shell-dock')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('shell-sidebar')), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('shell-split-view')),
        findsNothing,
      );

      final trackList = tester.getRect(
        find.byKey(PlayerShell.trackListRegionKey),
      );
      final gap = tester.getRect(find.byKey(PlayerShell.dockGapKey));
      final dock = tester.getRect(
        find.byKey(const ValueKey<String>('shell-dock')),
      );
      expect(trackList.bottom, lessThanOrEqualTo(gap.top));
      expect(gap.bottom, lessThanOrEqualTo(dock.top));
      expect(dock.width, width);
    }
  });

  testWidgets('keeps the scrollable list separate from the dock', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp(width: 320, trackCount: 20));
    await tester.pump();

    final list = find.byKey(const ValueKey<String>('shell-track-list'));
    final dock = find.byKey(const ValueKey<String>('shell-dock'));
    await tester.scrollUntilVisible(
      find.text('Track 20'),
      300,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    await tester.pump();

    expect(find.text('Track 20'), findsOneWidget);
    final finalTrack = tester.getRect(find.text('Track 20'));
    final dockRect = tester.getRect(dock);
    expect(finalTrack.bottom, lessThan(dockRect.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'does not overflow essential shell regions at 320px and scale 2',
    (tester) async {
      await tester.pumpWidget(
        _testApp(width: 320, textScaler: const TextScaler.linear(2)),
      );
      await tester.pump();

      for (final key in <Key>[
        const ValueKey<String>('shell-header'),
        const ValueKey<String>('shell-status'),
        const ValueKey<String>('shell-dock'),
      ]) {
        final rect = tester.getRect(find.byKey(key));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('resize preserves local state held above the shell', (
    tester,
  ) async {
    final shellKey = GlobalKey<_ResizableShellHarnessState>();

    await tester.pumpWidget(_resizableApp(width: 390, harnessKey: shellKey));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('shell-state-button')));
    await tester.pump();
    expect(find.text('Local value: 1'), findsOneWidget);

    await tester.pumpWidget(_resizableApp(width: 1440, harnessKey: shellKey));
    await tester.pump();

    expect(shellKey.currentState!.value, 1);
    expect(find.text('Local value: 1'), findsOneWidget);
    expect(find.byKey(PlayerShell.columnKey), findsOneWidget);
  });
}

Widget _testApp({
  required double width,
  int trackCount = 4,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    home: _sizedShell(
      width: width,
      textScaler: textScaler,
      child: _shell(trackCount: trackCount),
    ),
  );
}

Widget _resizableApp({
  required double width,
  required GlobalKey<_ResizableShellHarnessState> harnessKey,
}) {
  return MaterialApp(
    home: _sizedShell(
      width: width,
      child: _ResizableShellHarness(key: harnessKey),
    ),
  );
}

Widget _sizedShell({
  required double width,
  required Widget child,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  const height = 700.0;
  return OverflowBox(
    alignment: Alignment.topLeft,
    minWidth: width,
    maxWidth: width,
    minHeight: height,
    maxHeight: height,
    child: SizedBox(
      width: width,
      height: height,
      child: MediaQuery(
        data: MediaQueryData(size: Size(width, height), textScaler: textScaler),
        child: child,
      ),
    ),
  );
}

PlayerShell _shell({required int trackCount}) {
  return PlayerShell(
    header: const _ShellRegion(
      key: ValueKey<String>('shell-header'),
      text: 'Header',
    ),
    statusBar: const _ShellRegion(
      key: ValueKey<String>('shell-status'),
      text: 'Status',
    ),
    trackList: ListView.builder(
      key: const ValueKey<String>('shell-track-list'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: trackCount,
      itemBuilder: (context, index) => SizedBox(
        height: 60,
        child: Center(child: Text('Track ${index + 1}')),
      ),
    ),
    masterControlDock: const _ShellRegion(
      key: ValueKey<String>('shell-dock'),
      text: 'Dock',
    ),
  );
}

final class _ResizableShellHarness extends StatefulWidget {
  const _ResizableShellHarness({super.key});

  @override
  State<_ResizableShellHarness> createState() => _ResizableShellHarnessState();
}

final class _ResizableShellHarnessState extends State<_ResizableShellHarness> {
  int value = 0;

  @override
  Widget build(BuildContext context) {
    return PlayerShell(
      header: const _ShellRegion(
        key: ValueKey<String>('shell-header'),
        text: 'Header',
      ),
      statusBar: TextButton(
        key: const ValueKey<String>('shell-state-button'),
        onPressed: () => setState(() => value += 1),
        child: Text('Local value: $value'),
      ),
      trackList: ListView(
        key: const ValueKey<String>('shell-track-list'),
        children: const <Widget>[SizedBox(height: 160)],
      ),
      masterControlDock: const _ShellRegion(
        key: ValueKey<String>('shell-dock'),
        text: 'Dock',
      ),
    );
  }
}

final class _ShellRegion extends StatelessWidget {
  const _ShellRegion({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
