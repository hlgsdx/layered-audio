import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';

/// 页面本地的临时文件名状态，负责决定哪个文件名可以滚动。
///
/// 协调器由页面注入而不是做成单例，使文件名激活与播放/会话所有权分离，
/// 并在界面边界明确“同时只有一个活动文件名”的规则。
final class OverflowFilenameCoordinator extends ChangeNotifier {
  /// 当前唯一允许启动滚动动画的轨道。
  ProjectTrackId? _activeId;

  /// 列表滚动时暂时禁止文件名动画，避免竞争手势和布局。
  bool _listScrolling = false;

  /// 释放后忽略激活和通知请求。
  var _disposed = false;

  /// 当前被激活的文件名轨道。
  ProjectTrackId? get activeId => _activeId;

  /// 列表是否正在滚动。
  bool get listScrolling => _listScrolling;

  void activate(ProjectTrackId id) {
    if (_disposed) {
      return;
    }
    if (_activeId == id) {
      return;
    }
    _activeId = id;
    notifyListeners();
  }

  void clear() {
    if (_disposed) {
      return;
    }
    if (_activeId == null) {
      return;
    }
    _activeId = null;
    notifyListeners();
  }

  void setListScrolling(bool scrolling) {
    if (_disposed) {
      return;
    }
    if (_listScrolling == scrolling) {
      return;
    }
    _listScrolling = scrolling;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 经过测量、单行显示并受控处理溢出的文件名组件。
///
/// 能完整显示的文件名不会创建定时器或 ticker。发生溢出的文件名只有在被
/// 明确激活且等待约一秒后才创建动画控制器。完整原始值仍可通过 tooltip、
/// 无障碍语义和长按路径获取。
final class OverflowFilenameText extends StatefulWidget {
  const OverflowFilenameText({
    required this.filename,
    required this.trackId,
    required this.coordinator,
    this.style,
    this.onShowFullName,
    this.onMotionStarted,
    super.key,
  });

  /// 原始文件名，完整值用于语义、提示和长按回调。
  final String filename;

  /// 参与全局单活动文件名规则的轨道身份。
  final ProjectTrackId trackId;

  /// 页面级协调器，负责互斥激活和滚动暂停。
  final OverflowFilenameCoordinator coordinator;

  /// 文件名的可选文本样式。
  final TextStyle? style;

  /// 请求展示完整文件名的回调。
  final ValueChanged<String>? onShowFullName;

  /// 动画真正开始时的诊断回调。
  final VoidCallback? onMotionStarted;

  @override
  State<OverflowFilenameText> createState() => OverflowFilenameTextState();
}

final class _FilenameLayout {
  const _FilenameLayout({required this.textWidth, required this.availableWidth})
    : maxOffset = textWidth > availableWidth ? textWidth - availableWidth : 0.0;

  /// 文本测量得到的完整宽度。
  final double textWidth;

  /// 当前布局允许的可见宽度。
  final double availableWidth;

  /// 文本需要向左移动的最大距离。
  final double maxOffset;
}

final class OverflowFilenameTextState extends State<OverflowFilenameText>
    with SingleTickerProviderStateMixin {
  /// 溢出后等待用户明确激活的延迟。
  static const _startDelay = Duration(milliseconds: 1000);

  /// 横向滚动速度，值越小动画越慢。
  static const _pixelsPerSecond = 32.0;

  /// 仅在真正开始滚动时创建的动画控制器。
  AnimationController? _animationController;

  /// 等待激活延迟的计时器。
  Timer? _startTimer;

  /// 已测量但尚未排队应用的布局结果。
  _FilenameLayout? _pendingLayout;

  /// 防止同一帧重复安排布局回调。
  bool _layoutCallbackQueued = false;

  /// 最近一次文本测量宽度。
  double _textWidth = 0;

  /// 最近一次可用显示宽度。
  double _availableWidth = 0;

  /// 文本相对容器需要移动的最大距离。
  double _maxOffset = 0;

  /// 当前动画帧的横向偏移量。
  double _offset = 0;

  /// 动画是否已真正开始，用于避免重复回调。
  bool _motionStarted = false;

  /// 动画是否已经完成一次往返/滚动周期。
  bool _motionFinished = false;

  /// 系统无障碍或减少动态偏好是否关闭动画。
  bool _motionDisabled = false;

  /// 调试使用的构建次数，帮助验证动画不导致不必要重建。
  int _buildCount = 0;

  double get debugMeasuredWidth => _textWidth;

  double get debugAvailableWidth => _availableWidth;

  double get debugMaxOffset => _maxOffset;

  double get debugOffset => _offset;

  bool get debugIsOverflowing => _maxOffset > 0;

  bool get debugMotionStarted => _motionStarted;

  bool get debugStartTimerActive => _startTimer != null;

  bool get debugHasTicker => _animationController != null;

  int get debugBuildCount => _buildCount;

  @override
  void initState() {
    super.initState();
    widget.coordinator.addListener(_handleCoordinatorChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotionPreference(_motionPreference(context));
  }

  @override
  void didUpdateWidget(covariant OverflowFilenameText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.coordinator, widget.coordinator)) {
      oldWidget.coordinator.removeListener(_handleCoordinatorChanged);
      widget.coordinator.addListener(_handleCoordinatorChanged);
      _resetMotion();
    }
    if (oldWidget.filename != widget.filename ||
        oldWidget.trackId != widget.trackId ||
        oldWidget.style != widget.style) {
      _resetMotion();
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _startTimer = null;
    widget.coordinator.removeListener(_handleCoordinatorChanged);
    if (widget.coordinator.activeId == widget.trackId) {
      widget.coordinator.clear();
    }
    _disposeAnimationController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _buildCount++;
    final defaultStyle = DefaultTextStyle.of(context).style;
    final style = defaultStyle.merge(widget.style);
    final disabled = _motionPreference(context);
    if (disabled != _motionDisabled) {
      _queueMotionPreferenceUpdate(disabled);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.filename, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : painter.width;
        final layout = _FilenameLayout(
          textWidth: painter.width,
          availableWidth: availableWidth,
        );
        _queueLayoutUpdate(layout);

        final textHeight = painter.height;
        // `ClipRect` 从 `SizedBox` 接收严格的视口约束。子组件必须显式逃逸
        // 该约束，否则 Text 会先按视口宽度布局，移动时只能显示已经省略或
        // 裁剪后的文本，而不是完整文件名。`OverflowBox` 保持裁剪宽度不变，
        // 同时让平移的 Text 使用测量得到的完整内在宽度。
        final text = SizedBox(
          width: layout.textWidth,
          height: textHeight,
          child: Text(
            widget.filename,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: style,
          ),
        );
        final animation =
            _animationController ?? const AlwaysStoppedAnimation<double>(0);
        final viewport = RepaintBoundary(
          child: SizedBox(
            width: availableWidth,
            height: textHeight,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: layout.textWidth,
                maxWidth: layout.textWidth,
                minHeight: textHeight,
                maxHeight: textHeight,
                child: AnimatedBuilder(
                  animation: animation,
                  child: text,
                  builder: (context, child) {
                    final animatedOffset = animation.value
                        .clamp(0.0, layout.maxOffset)
                        .toDouble();
                    return Transform.translate(
                      offset: Offset(-animatedOffset, 0),
                      child: child,
                    );
                  },
                ),
              ),
            ),
          ),
        );

        return Semantics(
          container: true,
          label: widget.filename,
          value: layout.maxOffset > 0 ? '文件名已裁剪' : null,
          hint: disabled ? '点击查看完整文件名' : null,
          onTap: disabled
              ? () => widget.onShowFullName?.call(widget.filename)
              : null,
          child: Tooltip(
            message: widget.filename,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                widget.coordinator.activate(widget.trackId);
                if (disabled) {
                  widget.onShowFullName?.call(widget.filename);
                }
              },
              onLongPress: () => _showFullName(context),
              child: Align(alignment: Alignment.centerLeft, child: viewport),
            ),
          ),
        );
      },
    );
  }

  void _queueLayoutUpdate(_FilenameLayout layout) {
    final pending = _pendingLayout;
    if (pending != null && _sameLayout(pending, layout)) {
      return;
    }
    if (pending == null &&
        _sameLayout(
          _FilenameLayout(
            textWidth: _textWidth,
            availableWidth: _availableWidth,
          ),
          layout,
        )) {
      return;
    }
    _pendingLayout = layout;
    if (_layoutCallbackQueued) {
      return;
    }
    _layoutCallbackQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _layoutCallbackQueued = false;
      if (!mounted) {
        return;
      }
      final next = _pendingLayout;
      _pendingLayout = null;
      if (next == null ||
          (_sameLayout(
                _FilenameLayout(
                  textWidth: _textWidth,
                  availableWidth: _availableWidth,
                ),
                next,
              ) &&
              _maxOffset == next.maxOffset)) {
        return;
      }
      _textWidth = next.textWidth;
      _availableWidth = next.availableWidth;
      _maxOffset = next.maxOffset;
      _resetMotion();
      setState(() {});
      _configureMotion();
    });
  }

  void _queueMotionPreferenceUpdate(bool disabled) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _motionDisabled == disabled) {
        return;
      }
      _updateMotionPreference(disabled);
    });
  }

  void _updateMotionPreference(bool disabled) {
    if (_motionDisabled == disabled) {
      return;
    }
    _motionDisabled = disabled;
    _resetMotion();
    if (mounted) {
      setState(() {});
      _configureMotion();
    }
  }

  void _handleCoordinatorChanged() {
    if (!mounted) {
      return;
    }
    if (widget.coordinator.activeId != widget.trackId) {
      _resetMotion();
      setState(() {});
      return;
    }
    if (widget.coordinator.listScrolling) {
      _pauseAnimation();
    } else {
      _configureMotion();
    }
  }

  void _configureMotion() {
    if (!mounted || _maxOffset <= 0) {
      return;
    }
    final active = widget.coordinator.activeId == widget.trackId;
    if (!active || _motionDisabled) {
      _resetMotion();
      return;
    }
    if (widget.coordinator.listScrolling ||
        _motionFinished ||
        _animationController?.isAnimating == true ||
        _startTimer != null) {
      return;
    }
    _startTimer = Timer(_startDelay, () {
      _startTimer = null;
      if (!mounted ||
          widget.coordinator.activeId != widget.trackId ||
          widget.coordinator.listScrolling ||
          _motionDisabled ||
          _maxOffset <= 0) {
        return;
      }
      _startAnimation();
    });
  }

  void _startAnimation() {
    final controller = _animationController ??= _createAnimationController();
    controller.value = _offset.clamp(0.0, _maxOffset).toDouble();
    _motionStarted = true;
    if (mounted) {
      setState(() {});
    }
    widget.onMotionStarted?.call();
    if (!mounted || _animationController != controller) {
      return;
    }
    unawaited(_animateToEnd(controller));
  }

  Future<void> _animateToEnd(AnimationController controller) async {
    // 按剩余距离计算动画时长，使滚动暂停后继续移动和首次移动的视觉速度
    // 都保持在约 32 像素/秒。
    final remainingOffset = (_maxOffset - _offset).clamp(0.0, _maxOffset);
    final milliseconds = (remainingOffset / _pixelsPerSecond * 1000).ceil();
    if (milliseconds == 0) {
      _finishMotion(controller);
      return;
    }
    try {
      await controller.animateTo(
        _maxOffset,
        duration: Duration(milliseconds: milliseconds),
        curve: Curves.linear,
      );
    } on TickerCanceled {
      // 列表暂停滚动、切换活动轨道或释放组件都会有意取消动画；这不应冒泡
      // 成异步测试错误。
      return;
    }
    _finishMotion(controller);
  }

  void _finishMotion(AnimationController controller) {
    if (!mounted || _animationController != controller) {
      return;
    }
    if (_offset >= _maxOffset - 0.5) {
      _offset = _maxOffset;
      _motionFinished = true;
    }
  }

  AnimationController _createAnimationController() {
    final controller = AnimationController.unbounded(vsync: this);
    controller.addListener(() {
      if (!mounted || _animationController != controller) {
        return;
      }
      final next = controller.value.clamp(0.0, _maxOffset).toDouble();
      if ((next - _offset).abs() < 0.01) {
        return;
      }
      _offset = next;
    });
    return controller;
  }

  void _pauseAnimation() {
    _startTimer?.cancel();
    _startTimer = null;
    final controller = _animationController;
    if (controller == null) {
      return;
    }
    _offset = controller.value.clamp(0.0, _maxOffset).toDouble();
    controller.stop(canceled: false);
  }

  void _resetMotion() {
    _startTimer?.cancel();
    _startTimer = null;
    _disposeAnimationController();
    _offset = 0;
    _motionStarted = false;
    _motionFinished = false;
  }

  void _disposeAnimationController() {
    final controller = _animationController;
    _animationController = null;
    controller?.dispose();
  }

  Future<void> _showFullName(BuildContext context) async {
    final callback = widget.onShowFullName;
    if (callback != null) {
      callback(widget.filename);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('完整文件名'),
        content: SelectableText(widget.filename),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  bool _motionPreference(BuildContext context) {
    final mediaQuery = MediaQuery.maybeOf(context);
    return mediaQuery?.disableAnimations == true ||
        mediaQuery?.accessibleNavigation == true;
  }

  bool _sameLayout(_FilenameLayout first, _FilenameLayout second) {
    return (first.textWidth - second.textWidth).abs() < 0.01 &&
        (first.availableWidth - second.availableWidth).abs() < 0.01;
  }
}
