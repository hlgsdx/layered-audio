import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A non-interactive track-card region that starts a reorder drag after a
/// deliberate hold.
///
/// This wrapper intentionally owns only the hold affordance. Its caller keeps
/// ownership of the public `ReorderableList` drag-start API, so the component
/// does not create a second reorder/session owner. Wrap only card surface
/// regions that are safe to drag; buttons, sliders, menus and filename
/// inspection controls must remain outside this widget.
final class LongPressReorderSurface extends StatefulWidget {
  const LongPressReorderSurface({
    required this.child,
    required this.index,
    this.onReorderStarted,
    this.holdDuration = const Duration(seconds: 3),
    super.key,
  });

  final Widget child;

  /// Index supplied to Flutter's public reorderable-list drag listener.
  final int index;

  /// Called exactly once when a still-pressed pointer reaches [holdDuration].
  ///
  /// The recognizer is installed synchronously at pointer down by
  /// [_ThreeSecondReorderableDragStartListener], which is the public extension
  /// point for `ReorderableDragStartListener`. It does not synthesize events or
  /// call private framework APIs after the gesture arena closes.
  final ValueChanged<PointerDownEvent>? onReorderStarted;

  /// Kept configurable for focused tests; production defaults to three
  /// seconds, as required for the compact-player reorder affordance.
  final Duration holdDuration;

  @override
  State<LongPressReorderSurface> createState() =>
      _LongPressReorderSurfaceState();
}

final class _LongPressReorderSurfaceState
    extends State<LongPressReorderSurface> {
  Timer? _holdTimer;
  int? _activePointer;
  PointerDownEvent? _downEvent;
  bool _isPending = false;
  bool _isDragging = false;

  @override
  void dispose() {
    _clearHold(updateVisual: false);
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointer != null) {
      return;
    }

    _activePointer = event.pointer;
    _downEvent = event;
    setState(() => _isPending = true);
    _holdTimer = Timer(widget.holdDuration, _startReorder);
  }

  void _startReorder() {
    _holdTimer = null;
    final downEvent = _downEvent;
    if (!mounted ||
        _activePointer == null ||
        _isDragging ||
        downEvent == null) {
      return;
    }

    setState(() {
      _isPending = false;
      _isDragging = true;
    });
    unawaited(HapticFeedback.lightImpact());
    widget.onReorderStarted?.call(downEvent);
  }

  void _onPointerFinished(PointerEvent event) {
    if (event.pointer != _activePointer) {
      return;
    }
    _clearHold();
  }

  void _clearHold({bool updateVisual = true}) {
    _holdTimer?.cancel();
    _holdTimer = null;
    _activePointer = null;
    _downEvent = null;
    if (updateVisual && mounted && (_isPending || _isDragging)) {
      setState(() {
        _isPending = false;
        _isDragging = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final feedbackColor = _isDragging
        ? primary.withValues(alpha: 0.22)
        : _isPending
        ? primary.withValues(alpha: 0.12)
        : Colors.transparent;
    final feedbackBorder = _isDragging || _isPending
        ? primary.withValues(alpha: _isDragging ? 0.8 : 0.5)
        : Colors.transparent;

    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerFinished,
      onPointerCancel: _onPointerFinished,
      child: _ThreeSecondReorderableDragStartListener(
        index: widget.index,
        child: Stack(
          fit: StackFit.passthrough,
          children: <Widget>[
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedContainer(
                  key: const ValueKey<String>('long-press-reorder-feedback'),
                  duration: const Duration(milliseconds: 120),
                  decoration: BoxDecoration(
                    color: feedbackColor,
                    border: Border.all(color: feedbackBorder),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _ThreeSecondReorderableDragStartListener
    extends ReorderableDragStartListener {
  const _ThreeSecondReorderableDragStartListener({
    required super.index,
    required super.child,
  });

  @override
  MultiDragGestureRecognizer createRecognizer() =>
      DelayedMultiDragGestureRecognizer(
        delay: const Duration(seconds: 3),
        debugOwner: this,
      );
}
