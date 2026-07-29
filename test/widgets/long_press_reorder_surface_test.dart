import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/long_press_reorder_surface.dart';

void main() {
  testWidgets('does not start a reorder before the three-second hold', (
    tester,
  ) async {
    var starts = 0;
    await tester.pumpWidget(_surface(onReorderStarted: (_) => starts++));

    final gesture = await tester.startGesture(tester.getCenter(_surfaceFinder));
    await tester.pump(const Duration(seconds: 2, milliseconds: 900));

    expect(starts, 0);
    await gesture.up();
    await tester.pump();
    expect(starts, 0);
  });

  testWidgets('starts exactly once after a three-second hold', (tester) async {
    var starts = 0;
    await tester.pumpWidget(_surface(onReorderStarted: (_) => starts++));

    final gesture = await tester.startGesture(tester.getCenter(_surfaceFinder));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));

    expect(starts, 1);
    await gesture.up();
  });

  testWidgets('pointer cancellation clears a pending hold', (tester) async {
    var starts = 0;
    await tester.pumpWidget(_surface(onReorderStarted: (_) => starts++));

    final gesture = await tester.startGesture(tester.getCenter(_surfaceFinder));
    await tester.pump(const Duration(seconds: 1));
    await gesture.cancel();
    await tester.pump(const Duration(seconds: 3));

    expect(starts, 0);
  });

  testWidgets('disposal cancels a pending hold without a late callback', (
    tester,
  ) async {
    var starts = 0;
    await tester.pumpWidget(_surface(onReorderStarted: (_) => starts++));

    await tester.startGesture(tester.getCenter(_surfaceFinder));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));

    expect(starts, 0);
  });

  testWidgets('starts a public reorderable-list drag after three seconds', (
    tester,
  ) async {
    final items = <int>[0, 1];
    var reorderCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: ReorderableList(
          itemCount: items.length,
          itemBuilder: (context, index) => SizedBox(
            key: ValueKey<int>(items[index]),
            height: 100,
            child: LongPressReorderSurface(
              index: index,
              child: Text('track ${items[index]}'),
            ),
          ),
          onReorder: (oldIndex, newIndex) {
            reorderCalls++;
            if (newIndex > oldIndex) {
              newIndex -= 1;
            }
            items.insert(newIndex, items.removeAt(oldIndex));
          },
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('track 0')),
    );
    await tester.pump(const Duration(seconds: 3));
    await gesture.moveBy(const Offset(0, 50));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(reorderCalls, 1);
    expect(items, orderedEquals(<int>[1, 0]));
  });
}

final _surfaceFinder = find.byKey(const ValueKey<String>('reorder-surface'));

Widget _surface({required ValueChanged<PointerDownEvent> onReorderStarted}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 240,
          height: 80,
          child: LongPressReorderSurface(
            key: const ValueKey<String>('reorder-surface'),
            index: 0,
            onReorderStarted: onReorderStarted,
            child: const ColoredBox(color: Colors.black),
          ),
        ),
      ),
    ),
  );
}
