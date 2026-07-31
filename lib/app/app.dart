import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/bootstrap.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/presentation/current_project_player_page.dart';

/// 叠声的根应用，启动依赖由 AppBootstrap 创建而不是由 Widget 创建。
class LayeredAudioApp extends StatelessWidget {
  const LayeredAudioApp({this.bootstrap, super.key});

  /// 可注入的启动依赖；为空时由默认脚手架页等待外部提供启动器。
  final AppBootstrap? bootstrap;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Layered Audio',
      theme: AppTheme.dark(),
      home: bootstrap == null
          ? const _BootstrapPage()
          : _RuntimeHost(bootstrap: bootstrap!),
    );
  }
}

/// 启动异步期间保持明确的状态，不把未初始化项目伪装成已保存数据。
final class _RuntimeHost extends StatefulWidget {
  const _RuntimeHost({required this.bootstrap});

  final AppBootstrap bootstrap;

  @override
  State<_RuntimeHost> createState() => _RuntimeHostState();
}

final class _RuntimeHostState extends State<_RuntimeHost>
    with WidgetsBindingObserver {
  /// 只创建一次的启动 Future，避免重建时重复打开数据库和播放器。
  late final Future<BootstrappedProject> _runtime = widget.bootstrap
      .initialize();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(_forwardLifecycleState(state));
  }

  Future<void> _forwardLifecycleState(AppLifecycleState state) async {
    try {
      final runtime = await _runtime;
      await runtime.handleLifecycleState(state);
    } catch (_) {
      // 初始化错误已经由 FutureBuilder 展示；生命周期回调在释放期间不能
      // 再创建第二条错误路径。
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BootstrappedProject>(
      future: _runtime,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _BootstrapFailure(error: snapshot.error!);
        }
        final runtime = snapshot.data;
        if (runtime == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return _CurrentProjectRuntimeView(runtime: runtime);
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_disposeRuntime());
    super.dispose();
  }

  Future<void> _disposeRuntime() async {
    try {
      final runtime = await _runtime;
      await runtime.dispose();
    } finally {
      await widget.bootstrap.dispose();
    }
  }
}

/// 只把当前项目投影给页面；项目切换和浏览器不属于 MVP 页面职责。
final class _CurrentProjectRuntimeView extends StatefulWidget {
  const _CurrentProjectRuntimeView({required this.runtime});

  final BootstrappedProject runtime;

  @override
  State<_CurrentProjectRuntimeView> createState() =>
      _CurrentProjectRuntimeViewState();
}

final class _CurrentProjectRuntimeViewState
    extends State<_CurrentProjectRuntimeView> {
  /// 页面本地项目投影；运行时更新后通过 setState 刷新列表和标题。
  late MixProject _project = widget.runtime.project;

  /// 页面本地轨道顺序投影，播放器状态仍由会话控制器单独提供。
  late List<ProjectTrack> _tracks = List<ProjectTrack>.of(
    widget.runtime.tracks,
  );

  @override
  Widget build(BuildContext context) {
    return CurrentProjectPlayerPage(
      session: widget.runtime.session,
      project: _project,
      tracks: _tracks,
      assets: widget.runtime.assets,
      capabilities: widget.runtime.session.state.capabilities,
      onImport: widget.runtime.mediaImporter == null
          ? null
          : () async {
              final result = await widget.runtime.importSelected();
              if (!mounted) {
                return;
              }
              if (result.hasSuccess) {
                setState(() {
                  _tracks = List<ProjectTrack>.of(widget.runtime.tracks);
                  _project = widget.runtime.project;
                });
              }
              ApplicationFailure? failure = result.selectionFailure;
              for (final item in result.items) {
                if (failure == null && item.failure != null) {
                  failure = item.failure;
                }
              }
              if (failure != null) {
                _showImportFailure(failure);
              }
            },
      onRenameProject: (title) async {
        final project = await widget.runtime.renameProject(title);
        if (mounted) {
          setState(() => _project = project);
        }
      },
      onReloadTrack: (track) async {
        final asset = widget.runtime.assets[track.mediaAssetId];
        if (asset != null) {
          await widget.runtime.session.reloadTrack(
            track.id,
            LocalPlayableSource(
              assetId: asset.id,
              locator: asset.managedLocator,
            ),
          );
        }
      },
      onKeepTrackPaused: (track) =>
          widget.runtime.session.keepTrackPaused(track.id),
      onRemoveTrack: (track) async {
        await widget.runtime.removeTrack(track.id);
        if (mounted) {
          setState(() {
            _tracks = List<ProjectTrack>.of(widget.runtime.tracks);
            _project = _copyProjectWithTracks(_tracks);
          });
        }
      },
      onReorderTracks: (tracks) async {
        final ordered = await widget.runtime.reorderTracks(tracks);
        if (mounted) {
          setState(() {
            _tracks = List<ProjectTrack>.of(ordered);
            _project = _copyProjectWithTracks(_tracks);
          });
        }
      },
      onCleanupUnusedMedia:
          widget.runtime.mediaImporter == null ||
              !widget.runtime.session.state.capabilities.durableManagedImport
          ? null
          : () => _showUnusedMediaCleanup(context),
    );
  }

  Future<void> _showUnusedMediaCleanup(BuildContext context) async {
    final importer = widget.runtime.mediaImporter;
    if (importer == null) {
      return;
    }
    try {
      final summary = await importer.findUnusedMedia();
      if (!context.mounted) {
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('清理未使用媒体'),
          content: Text(
            '发现 ${summary.assets.length} 个未引用媒体，共 ${_formatBytes(summary.totalBytes)}。删除后不可从应用内恢复。',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('确认删除'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) {
        return;
      }
      final result = await importer.cleanUnusedMedia(
        assetIds: summary.assets.map((asset) => asset.id),
        confirmed: true,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已清理 ${result.cleanedCount} 个媒体资产')),
        );
      }
    } on ApplicationFailure catch (failure) {
      _showImportFailure(failure);
    }
  }

  MixProject _copyProjectWithTracks(List<ProjectTrack> tracks) {
    final project = _project;
    return MixProject(
      id: project.id,
      title: project.title,
      trackIds: tracks.map((track) => track.id),
      masterVolume: project.masterVolume,
      createdAt: project.createdAt,
      updatedAt: DateTime.now().toUtc(),
      lastOpenedAt: project.lastOpenedAt,
      schemaVersion: project.schemaVersion,
    );
  }

  void _showImportFailure(ApplicationFailure failure) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(failure.userMessage)));
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KiB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
}

/// 脚手架阶段的占位页面只在测试或未提供启动依赖时使用。
final class _BootstrapPage extends StatelessWidget {
  const _BootstrapPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('叠声\nLayered Audio')));
  }
}

/// 数据库或平台能力初始化失败时保留结构化错误文本，避免显示假项目。
final class _BootstrapFailure extends StatelessWidget {
  const _BootstrapFailure({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('项目初始化失败\n$error', textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// 集中保留根应用启动入口，默认启动持久化当前项目运行时。
void runLayeredAudioApp([AppBootstrap? bootstrap]) {
  runApp(
    LayeredAudioApp(bootstrap: bootstrap ?? AppBootstrap.platformDefault()),
  );
}
