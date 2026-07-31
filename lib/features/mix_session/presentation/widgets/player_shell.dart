import 'package:flutter/material.dart';

/// 在所有支持的屏幕宽度上复用的纵向播放器外框。
///
/// 外框只接收界面插槽，不读取会话状态，也不拥有播放器资源，因此尺寸变化
/// 触发重建时不会创建、替换或释放播放会话。调用方提供可滚动的 [trackList]；
/// 若卡片需要底部留白，应由该滚动区域自行设置内容内边距。
final class PlayerShell extends StatelessWidget {
  const PlayerShell({
    required this.header,
    required this.statusBar,
    required this.trackList,
    required this.masterControlDock,
    this.dockListGap = 12,
    this.resizeToAvoidBottomInset = true,
    super.key,
  }) : assert(dockListGap >= 0);

  /// 顶部界面区域，具体内容由调用方单独组合。
  final Widget header;

  /// 项目与导入状态区域，具体内容与此结构外框分开组合。
  final Widget statusBar;

  /// 页面主要的独立滚动内容区域。
  final Widget trackList;

  /// 放在滚动列表外的聚合控制区域。
  final Widget masterControlDock;

  /// 滚动视口与底部控制栏之间始终存在的视觉间距。
  ///
  /// 控制栏参与此 [Column] 的布局而不是覆盖列表，因此这里是真实的分隔，
  /// 不是用来补偿被遮挡内容的间距。
  final double dockListGap;

  /// 键盘出现时是否让 Scaffold 重新计算可用高度。
  final bool resizeToAvoidBottomInset;

  /// 测试和语义定位使用的稳定结构 key。
  static const scaffoldKey = ValueKey<String>('player-shell-scaffold');
  static const safeAreaKey = ValueKey<String>('player-shell-safe-area');
  static const columnKey = ValueKey<String>('player-shell-column');
  static const trackListRegionKey = ValueKey<String>(
    'player-shell-track-list-region',
  );
  static const dockGapKey = ValueKey<String>('player-shell-dock-gap');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: scaffoldKey,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SafeArea(
        key: safeAreaKey,
        child: Column(
          key: columnKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            header,
            statusBar,
            Expanded(
              key: trackListRegionKey,
              child: Semantics(
                container: true,
                label: 'Track list',
                child: trackList,
              ),
            ),
            SizedBox(key: dockGapKey, height: dockListGap),
            masterControlDock,
          ],
        ),
      ),
    );
  }
}
