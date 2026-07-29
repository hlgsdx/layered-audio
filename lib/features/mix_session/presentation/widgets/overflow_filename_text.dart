import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';

/// Page-local ephemeral state for the filename that is allowed to move.
///
/// A coordinator is intentionally supplied by the page instead of being a
/// singleton. This keeps filename activation separate from playback/session
/// ownership and makes the one-active rule explicit at the presentation
/// boundary.
final class OverflowFilenameCoordinator extends ChangeNotifier {
  ProjectTrackId? _activeId;
  bool _listScrolling = false;
  var _disposed = false;

  ProjectTrackId? get activeId => _activeId;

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

/// A measured, single-line filename with deliberately controlled overflow.
///
/// Fitting names never create a timer or ticker. An overflowing name only
/// creates its animation controller after it is explicitly active and the
/// approximately one-second start delay has elapsed. The full original value
/// remains available through the tooltip, semantics, and long-press path.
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

  final String filename;
  final ProjectTrackId trackId;
  final OverflowFilenameCoordinator coordinator;
  final TextStyle? style;
  final ValueChanged<String>? onShowFullName;
  final VoidCallback? onMotionStarted;

  @override
  State<OverflowFilenameText> createState() => OverflowFilenameTextState();
}

final class _FilenameLayout {
  const _FilenameLayout({required this.textWidth, required this.availableWidth})
    : maxOffset = textWidth > availableWidth ? textWidth - availableWidth : 0.0;

  final double textWidth;
  final double availableWidth;
  final double maxOffset;
}

final class OverflowFilenameTextState extends State<OverflowFilenameText>
    with SingleTickerProviderStateMixin {
  static const _startDelay = Duration(milliseconds: 1000);
  static const _pixelsPerSecond = 32.0;

  AnimationController? _animationController;
  Timer? _startTimer;
  _FilenameLayout? _pendingLayout;
  bool _layoutCallbackQueued = false;
  double _textWidth = 0;
  double _availableWidth = 0;
  double _maxOffset = 0;
  double _offset = 0;
  bool _motionStarted = false;
  bool _motionFinished = false;
  bool _motionDisabled = false;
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
        // `ClipRect` receives the tight viewport constraint from `SizedBox`.
        // Its child must explicitly escape that constraint; otherwise the Text
        // is laid out at the viewport width first and moving it only reveals
        // the ellipsized/clipped layout rather than the original filename.
        // `OverflowBox` keeps the clip at the visible width while giving the
        // translated Text its full measured intrinsic width.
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
    // The duration is calculated from the remaining distance. This keeps the
    // apparent speed at roughly 32 px/s after a scrolling pause as well as on
    // the initial run.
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
      // A scroll pause, new active track, or disposal intentionally cancels
      // this animation. It must not surface as an asynchronous test error.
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
