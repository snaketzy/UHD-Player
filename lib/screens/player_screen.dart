import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vlc_player/vlc_player.dart';

import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// 播放器界面：承载 VLC 播放视图与自定义控制条。
///
/// [sources] 为按播放顺序排列的本地文件路径；长度 > 1 时（如 DVD 的多段 VOB）
/// 会以播放列表形式自动连续播放。
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.title,
    required this.sources,
    required this.settings,
  });

  final String title;
  final List<String> sources;
  final SettingsService settings;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final VlcPlayerController _controller;
  Timer? _hideTimer;
  bool _controlsVisible = true;
  List<VlcTrackDescription> _audioTracks = [];
  List<VlcTrackDescription> _subtitleTracks = [];
  bool _tracksLoaded = false;

  // —— 进度条悬停预览 ——
  static const _thumbChannel = MethodChannel('uhd_player/seek_thumbnail');
  // Slider 轨道相对控件左右的内缩，与进度条显式指定的 overlayRadius 保持一致。
  static const double _trackInset = 24;
  static const double _thumbWidth = 240;
  static const int _thumbCacheLimit = 300;

  final GlobalKey _seekBarKey = GlobalKey();
  // 鼠标在进度条控件内的 x；null 表示未悬停。
  double? _hoverX;
  double _hoverBarLeft = 0;
  double _hoverBarWidth = 0;
  bool _seekDragging = false;
  // 按时间分桶缓存，插入顺序即 LRU 顺序。
  final Map<int, Uint8List> _thumbCache = {};
  String? _thumbPath;
  int? _thumbBucket;
  ({String path, int bucket, double fraction})? _thumbPending;
  bool _thumbBusy = false;
  bool _thumbUnsupported = false;
  Uint8List? _thumbBytes;

  @override
  void initState() {
    super.initState();
    final options = [
      '--avcodec-hw=${widget.settings.hardwareDecode ? 'any' : 'none'}',
    ];
    final mediaSources = widget.sources
        .map((p) => VlcMediaSource(uri: Uri.file(p)))
        .toList();

    if (mediaSources.length == 1) {
      _controller = VlcPlayerController(
        mediaSource: mediaSources.first,
        autoPlay: true,
        options: options,
      );
    } else {
      _controller = VlcPlayerController(options: options);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _controller.setPlaylist(
          mediaSources,
          autoPlay: true,
          autoAdvance: true,
        );
      });
    }
    _controller.addListener(_onValueChanged);
    _resetHideTimer();
  }

  void _onValueChanged() {
    if (!_tracksLoaded && _controller.value.isReady) {
      _tracksLoaded = true;
      _loadTracks();
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadTracks() async {
    try {
      final audio = await _controller.getAudioTracks();
      final subs = await _controller.getSubtitleTracks();
      if (!mounted) return;
      setState(() {
        _audioTracks = audio;
        _subtitleTracks = subs;
      });
    } catch (_) {
      // 部分媒体可能不支持轨道查询，忽略即可。
    }
  }

  void _resetHideTimer() {
    _hideTimer?.cancel();
    setState(() => _controlsVisible = true);
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      // 鼠标停在进度条上预览时保持控制条可见。
      if (_hoverX != null) {
        _resetHideTimer();
        return;
      }
      setState(() => _controlsVisible = false);
    });
  }

  /// 当前播放条目的本地文件路径（多段播放列表时取当前段）。
  String? get _currentSourcePath {
    if (widget.sources.length == 1) return widget.sources.first;
    final index = _controller.playlistIndex ?? 0;
    return index >= 0 && index < widget.sources.length
        ? widget.sources[index]
        : null;
  }

  double get _thumbAspect {
    final size = _controller.value.videoSize;
    if (size == null || size.width <= 0 || size.height <= 0) return 16 / 9;
    return (size.width / size.height).clamp(1.0, 2.4);
  }

  /// 进度条控件内的 x 换算为 0~1 的播放进度。
  double _hoverFraction(double x, double barWidth) {
    final trackWidth = barWidth - _trackInset * 2;
    if (trackWidth <= 0) return 0;
    return ((x - _trackInset) / trackWidth).clamp(0.0, 1.0);
  }

  void _onSeekBarPointer(PointerEvent event) {
    final size = _seekBarKey.currentContext?.size;
    final durationMs = _controller.value.duration.inMilliseconds;
    if (size == null || durationMs <= 0) return;
    setState(() {
      _hoverX = event.localPosition.dx;
      _hoverBarLeft = event.position.dx - event.localPosition.dx;
      _hoverBarWidth = size.width;
    });
    final path = _currentSourcePath;
    if (path == null || _thumbUnsupported) return;
    final fraction = _hoverFraction(event.localPosition.dx, size.width);
    // 整条时间轴最多约 600 张，单桶 1~10 秒。
    final bucketMs = (durationMs / 600).clamp(1000, 10000);
    final bucket = (fraction * durationMs / bucketMs).floor();
    _requestThumb(
      path,
      bucket,
      (bucket * bucketMs / durationMs).clamp(0.0, 1.0),
    );
  }

  void _onSeekBarPointerEnd(PointerEvent event) {
    _seekDragging = false;
    final size = _seekBarKey.currentContext?.size;
    if (size == null || !size.contains(event.localPosition)) _clearHover();
  }

  void _clearHover() {
    _thumbBucket = null;
    _thumbPending = null;
    if (_hoverX == null) return;
    setState(() {
      _hoverX = null;
      _thumbBytes = null;
    });
  }

  void _requestThumb(String path, int bucket, double fraction) {
    if (path != _thumbPath) {
      _thumbCache.clear();
      _thumbPath = path;
      _thumbBucket = null;
    }
    if (bucket == _thumbBucket) return;
    _thumbBucket = bucket;
    final cached = _thumbCache.remove(bucket);
    if (cached != null) {
      _thumbCache[bucket] = cached;
      _thumbPending = null;
      setState(() => _thumbBytes = cached);
      return;
    }
    _thumbPending = (path: path, bucket: bucket, fraction: fraction);
    _pumpThumbs();
  }

  /// 同一时刻只有一个在途请求；鼠标移动期间只保留最新的待发请求。
  Future<void> _pumpThumbs() async {
    if (_thumbBusy) return;
    _thumbBusy = true;
    while (mounted && _thumbPending != null) {
      final req = _thumbPending!;
      _thumbPending = null;
      final pixelWidth =
          (_thumbWidth * MediaQuery.devicePixelRatioOf(context)).round();
      Uint8List? bytes;
      try {
        bytes = await _thumbChannel.invokeMethod<Uint8List>('thumbnail', {
          'path': req.path,
          'position': req.fraction,
          'width': pixelWidth,
          'height': (pixelWidth / _thumbAspect).round(),
          'hwDecode': widget.settings.hardwareDecode,
        });
      } on MissingPluginException {
        _thumbUnsupported = true;
      } catch (_) {
        // 单帧失败不影响后续请求。
      }
      if (!mounted) break;
      if (bytes == null || req.path != _thumbPath) continue;
      _thumbCache[req.bucket] = bytes;
      if (_thumbCache.length > _thumbCacheLimit) {
        _thumbCache.remove(_thumbCache.keys.first);
      }
      // 快速划动时先显示途中的帧，停下后必然落到当前桶。
      if (_hoverX != null &&
          (req.bucket == _thumbBucket || _thumbPending != null)) {
        setState(() => _thumbBytes = bytes);
      }
    }
    _thumbBusy = false;
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.removeListener(_onValueChanged);
    _controller.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final value = _controller.value;
    return Scaffold(
      backgroundColor: Colors.black,
      body: MouseRegion(
        onHover: (_) => _resetHideTimer(),
        child: GestureDetector(
          onTap: () {
            if (_controlsVisible) {
              _hideTimer?.cancel();
              setState(() => _controlsVisible = false);
            } else {
              _resetHideTimer();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: VlcPlayer(
                  controller: _controller,
                  fit: VlcVideoFit.contain,
                ),
              ),
              if (value.isBuffering || value.state == VlcPlaybackState.opening)
                const Center(
                  child: CircularProgressIndicator(color: AppTheme.accent),
                ),
              if (value.hasError)
                Center(
                  child: Text(
                    '播放失败：${value.errorDescription ?? '未知错误'}',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              _buildTopBar(),
              _buildBottomBar(value),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 200),
      top: _controlsVisible ? 0 : -60,
      left: 0,
      right: 0,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black87, Colors.transparent],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: Text(
                widget.title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(VlcPlayerValue value) {
    final duration = value.duration;
    final position = value.position;
    final maxMs = duration.inMilliseconds.toDouble();
    final posMs = position.inMilliseconds
        .toDouble()
        .clamp(0, maxMs <= 0 ? 1 : maxMs)
        .toDouble();

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 200),
      bottom: _controlsVisible ? 0 : -120,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Colors.black87, Colors.transparent],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(_formatDuration(position),
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                Expanded(child: _buildSeekBar(value, maxMs, posMs)),
                Text(_formatDuration(duration),
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
              ],
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    value.isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    value.isPlaying ? _controller.pause() : _controller.play();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.volume_up, color: Colors.white),
                  onPressed: () {},
                ),
                SizedBox(
                  width: 100,
                  child: Slider(
                    value: value.volume.clamp(0, 200).toDouble(),
                    max: 200,
                    onChanged: (v) => _controller.setVolume(v.round()),
                  ),
                ),
                const Spacer(),
                _trackMenuButton(
                  icon: Icons.audiotrack,
                  tooltip: '音轨',
                  tracks: _audioTracks,
                  onSelect: (id) => _controller.setAudioTrack(id),
                ),
                _subtitleMenuButton(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeekBar(VlcPlayerValue value, double maxMs, double posMs) {
    final hoverX = _hoverX;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Listener 同时覆盖悬停与按住拖动，拖动 seek 时预览同样跟随。
        Listener(
          key: _seekBarKey,
          onPointerHover: _onSeekBarPointer,
          onPointerDown: (event) {
            _seekDragging = true;
            _onSeekBarPointer(event);
          },
          onPointerMove: _onSeekBarPointer,
          onPointerUp: _onSeekBarPointerEnd,
          onPointerCancel: _onSeekBarPointerEnd,
          child: MouseRegion(
            onExit: (_) {
              if (!_seekDragging) _clearHover();
            },
            child: SliderTheme(
              // 显式固定 overlay 半径，使轨道内缩恒为 _trackInset，悬停位置才能与轨道对齐。
              data: SliderTheme.of(context).copyWith(
                overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: _trackInset,
                ),
              ),
              child: Slider(
                value: maxMs <= 0 ? 0 : posMs,
                max: maxMs <= 0 ? 1 : maxMs,
                onChanged: value.isSeekable && maxMs > 0
                    ? (v) =>
                        _controller.seekTo(Duration(milliseconds: v.round()))
                    : null,
              ),
            ),
          ),
        ),
        if (hoverX != null && maxMs > 0)
          _buildSeekPreview(hoverX, value.duration),
      ],
    );
  }

  /// 进度条上方的预览浮窗：缩略图 + 时间，跟随鼠标水平移动。
  Widget _buildSeekPreview(double hoverX, Duration duration) {
    final fraction = _hoverFraction(hoverX, _hoverBarWidth);
    final centerX = hoverX.clamp(
      _trackInset,
      math.max(_trackInset, _hoverBarWidth - _trackInset),
    );
    // 以鼠标为中心，贴近窗口左右边缘时停住不出界。
    final maxLeft = math.max(
      8.0,
      MediaQuery.sizeOf(context).width - _thumbWidth - 8,
    );
    final left =
        (_hoverBarLeft + centerX - _thumbWidth / 2).clamp(8.0, maxLeft) -
        _hoverBarLeft;
    final bytes = _thumbBytes;
    final showImage = !_thumbUnsupported && _currentSourcePath != null;

    return Positioned(
      left: left,
      top: 0,
      child: IgnorePointer(
        child: FractionalTranslation(
          translation: const Offset(0, -1),
          child: SizedBox(
            width: _thumbWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showImage)
                  Container(
                    height: _thumbWidth / _thumbAspect,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, blurRadius: 12),
                      ],
                    ),
                    child: bytes == null
                        ? null
                        : Image.memory(
                            bytes,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          ),
                  ),
                const SizedBox(height: 6),
                Text(
                  _formatDuration(duration * fraction),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _trackMenuButton({
    required IconData icon,
    required String tooltip,
    required List<VlcTrackDescription> tracks,
    required ValueChanged<int> onSelect,
  }) {
    return PopupMenuButton<int>(
      tooltip: tooltip,
      icon: Icon(icon, color: Colors.white),
      enabled: tracks.isNotEmpty,
      itemBuilder: (context) => tracks
          .map((t) => PopupMenuItem(
                value: t.id,
                child: Text(t.language != null ? '${t.name} (${t.language})' : t.name),
              ))
          .toList(),
      onSelected: onSelect,
    );
  }

  Widget _subtitleMenuButton() {
    return PopupMenuButton<String>(
      tooltip: '字幕',
      icon: const Icon(Icons.subtitles, color: Colors.white),
      itemBuilder: (context) => [
        const PopupMenuItem(value: '__off__', child: Text('关闭字幕')),
        ..._subtitleTracks.map((t) => PopupMenuItem(
              value: 't:${t.id}',
              child: Text(t.language != null ? '${t.name} (${t.language})' : t.name),
            )),
        const PopupMenuItem(value: '__load__', child: Text('加载字幕文件...')),
      ],
      onSelected: (value) async {
        if (value == '__off__') {
          await _controller.disableSubtitle();
        } else if (value == '__load__') {
          final result = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['srt', 'ass', 'ssa', 'sub'],
          );
          final path = result?.files.single.path;
          if (path != null) {
            await _controller.addSubtitle(Uri.file(path));
          }
        } else if (value.startsWith('t:')) {
          await _controller.setSubtitleTrack(int.parse(value.substring(2)));
        }
      },
    );
  }
}
