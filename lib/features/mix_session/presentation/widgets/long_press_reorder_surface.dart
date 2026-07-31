import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 轨道卡片中的非交互区域，长按一段明确时间后开始重新排序拖拽。
///
/// 此包装器只负责长按手势。调用方仍拥有公开的 `ReorderableList` 拖拽启动
/// 接口，因此组件不会创建第二个排序或会话所有者。只能包装适合拖拽的卡片
/// 表面；按钮、滑块、菜单和文件名查看控件必须留在此组件之外。
final class LongPressReorderSurface extends StatefulWidget {
  const LongPressReorderSurface({
    required this.child,
    required this.index,
    this.onReorderStarted,
    this.holdDuration = const Duration(seconds: 3),
    super.key,
  });

  final Widget child;

  /// 传给 Flutter 公开可排序列表拖拽监听器的索引。
  final int index;

  /// 指针持续按住达到 [holdDuration] 时恰好调用一次。
  ///
  /// [_ThreeSecondReorderableDragStartListener] 会在指针按下时同步安装识别器；
  /// 这是 `ReorderableDragStartListener` 的公开扩展点，不会在手势竞技场结束
  /// 后伪造事件或调用 Flutter 私有 API。
  final ValueChanged<PointerDownEvent>? onReorderStarted;

  /// 为便于针对性测试保留可配置性；生产默认三秒，符合紧凑播放器的排序交互
  /// 要求。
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
