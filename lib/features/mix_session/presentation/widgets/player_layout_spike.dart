import 'package:flutter/material.dart';

/// A deliberately neutral layout harness for the Section 1 feasibility spike.
///
/// This is not the player theme or production card implementation. It fixes
/// only the component hierarchy and the sizing relationships that the formal
/// redesign will consume. The session is injected as an identity and is never
/// created, replaced, or disposed by this presentation-only harness.
final class PlayerLayoutSpike extends StatefulWidget {
  const PlayerLayoutSpike({
    required this.sessionIdentity,
    required this.trackCount,
    this.playingCount = 0,
    this.constraintSize,
    super.key,
  });

  final Object sessionIdentity;
  final int trackCount;
  final int playingCount;
  final Size? constraintSize;

  @override
  State<PlayerLayoutSpike> createState() => PlayerLayoutSpikeState();
}

final class PlayerLayoutSpikeState extends State<PlayerLayoutSpike> {
  double _masterVolume = 0.72;

  int get debugSessionIdentity => identityHashCode(widget.sessionIdentity);

  double get debugMasterVolume => _masterVolume;

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      key: const ValueKey<String>('layout-spike-scaffold'),
      body: SafeArea(
        key: const ValueKey<String>('layout-spike-safe-area'),
        child: Column(
          key: const ValueKey<String>('layout-spike-player-column'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _PlayerHeaderSpike(
              key: const ValueKey<String>('layout-spike-player-header'),
            ),
            _ProjectStatusBarSpike(
              key: const ValueKey<String>('layout-spike-project-status'),
              trackCount: widget.trackCount,
              playingCount: widget.playingCount,
            ),
            Expanded(
              child: _TrackListSpike(
                key: const ValueKey<String>('layout-spike-track-list'),
                trackCount: widget.trackCount,
              ),
            ),
            _MasterControlDockSpike(
              key: const ValueKey<String>('layout-spike-master-dock'),
              trackCount: widget.trackCount,
              playingCount: widget.playingCount,
              masterVolume: _masterVolume,
              onMasterVolumeChanged: (value) =>
                  setState(() => _masterVolume = value),
            ),
          ],
        ),
      ),
    );
    final size = widget.constraintSize;
    if (size == null) {
      return scaffold;
    }
    return SizedBox(
      width: size.width,
      height: size.height,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(size: size),
        child: scaffold,
      ),
    );
  }
}

final class _PlayerHeaderSpike extends StatelessWidget {
  const _PlayerHeaderSpike({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: <Widget>[
          const SizedBox(width: 44, height: 44, child: Icon(Icons.menu)),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('叠声', maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('布局验证', maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 44, height: 44, child: Icon(Icons.more_horiz)),
        ],
      ),
    );
  }
}

final class _ProjectStatusBarSpike extends StatelessWidget {
  const _ProjectStatusBarSpike({
    required this.trackCount,
    required this.playingCount,
    super.key,
  });

  final int trackCount;
  final int playingCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Row(
        children: <Widget>[
          const Icon(Icons.graphic_eq, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$trackCount tracks · $playingCount playing',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          OutlinedButton(onPressed: () {}, child: const Text('导入音频')),
        ],
      ),
    );
  }
}

final class _TrackListSpike extends StatelessWidget {
  const _TrackListSpike({required this.trackCount, super.key});

  final int trackCount;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      key: const ValueKey<String>('layout-spike-track-list-scrollable'),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      itemCount: trackCount,
      itemBuilder: (context, index) => _TrackCardSpike(
        key: ValueKey<String>('layout-spike-track-card-${index + 1}'),
        index: index,
      ),
    );
  }
}

final class _TrackCardSpike extends StatelessWidget {
  const _TrackCardSpike({required this.index, super.key});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              SizedBox(
                width: 36,
                height: 36,
                child: Center(child: Text('${index + 1}')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'track_${(index + 1).toString().padLeft(2, '0')}.wav',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.more_vert),
              ),
            ],
          ),
          _FlexibleSliderRow(
            key: ValueKey<String>('layout-spike-progress-${index + 1}'),
            leading: '00:00',
            trailing: '03:36',
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              IconButton(onPressed: () {}, icon: const Icon(Icons.replay_10)),
              const SizedBox(
                width: 52,
                height: 52,
                child: Center(child: Icon(Icons.play_arrow)),
              ),
              IconButton(onPressed: () {}, icon: const Icon(Icons.forward_10)),
            ],
          ),
          _FlexibleSliderRow(
            key: ValueKey<String>('layout-spike-volume-${index + 1}'),
            leading: '🔊',
            trailing: '72%',
          ),
        ],
      ),
    );
  }
}

final class _FlexibleSliderRow extends StatelessWidget {
  const _FlexibleSliderRow({
    required this.leading,
    required this.trailing,
    super.key,
  });

  final String leading;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
          width: 48,
          child: Text(leading, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        Expanded(child: Slider(value: 0.42, onChanged: (_) {})),
        SizedBox(
          width: 48,
          child: Text(
            trailing,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

final class _MasterControlDockSpike extends StatelessWidget {
  const _MasterControlDockSpike({
    required this.trackCount,
    required this.playingCount,
    required this.masterVolume,
    required this.onMasterVolumeChanged,
    super.key,
  });

  final int trackCount;
  final int playingCount;
  final double masterVolume;
  final ValueChanged<double> onMasterVolumeChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 52,
              height: 52,
              child: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.play_arrow),
              ),
            ),
            Flexible(
              child: Text(
                '$playingCount / $trackCount · playing',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 44, height: 44, child: Icon(Icons.volume_up)),
            Expanded(
              child: Slider(
                key: const ValueKey<String>('layout-spike-master-volume'),
                value: masterVolume,
                onChanged: onMasterVolumeChanged,
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                '${(masterVolume * 100).round()}%',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
