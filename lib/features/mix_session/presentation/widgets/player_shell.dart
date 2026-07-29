import 'package:flutter/material.dart';

/// The shared, vertical player frame used on every supported screen width.
///
/// The shell deliberately accepts presentation slots only.  It neither reads
/// session state nor owns player resources, so rebuilding it for a resize
/// cannot create, replace, or dispose a playback session.  Callers provide a
/// scrollable [trackList] and should give that scrollable its own content
/// padding when a card-specific bottom inset is needed.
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

  /// The top presentation region. Its final content is introduced separately.
  final Widget header;

  /// The project/import presentation region. Its final content is introduced
  /// separately from this structural shell.
  final Widget statusBar;

  /// The page's primary, independently scrolling content region.
  final Widget trackList;

  /// The aggregate control region kept outside the scrollable list.
  final Widget masterControlDock;

  /// Persistent visual clearance between the scrollable viewport and dock.
  ///
  /// The dock participates in this [Column], rather than overlaying the list,
  /// so this is separation rather than compensation for hidden content.
  final double dockListGap;

  final bool resizeToAvoidBottomInset;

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
