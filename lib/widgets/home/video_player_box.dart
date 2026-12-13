import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../theme/app_radius.dart';
import '../../theme/home_colors.dart';

/// Observer navigasi global agar setiap [VideoPlayerBox] otomatis pause
/// saat pengguna berpindah ke halaman lain (mis. membuka Detail Laporan).
final RouteObserver<ModalRoute<void>> videoRouteObserver =
    RouteObserver<ModalRoute<void>>();

/// Helper untuk mengecek apakah path/URL merupakan file video.
bool isVideoMedia(String? path) {
  if (path == null || path.isEmpty) return false;
  final lower = path.toLowerCase();
  return lower.endsWith('.mp4') ||
      lower.endsWith('.mov') ||
      lower.endsWith('.avi') ||
      lower.endsWith('.mkv') ||
      lower.endsWith('.m4v') ||
      lower.endsWith('.webm') ||
      lower.contains('video');
}

/// Widget pemutar video interaktif dengan tombol Play/Pause,
/// progress bar waktu, dan penanganan lokal/network yang andal.
class VideoPlayerBox extends StatefulWidget {
  const VideoPlayerBox({
    super.key,
    required this.videoUrl,
    this.height,
    this.aspectRatio,
    this.fit = BoxFit.cover,
  });

  /// URL atau file path video lokal.
  final String videoUrl;

  /// Tinggi opsional dari wadah video.
  final double? height;

  /// Rasio aspek opsional (default 16/9 jika null).
  final double? aspectRatio;

  /// Mode penyesuaian frame video agar tidak gepeng (default [BoxFit.cover]).
  final BoxFit fit;

  @override
  State<VideoPlayerBox> createState() => _VideoPlayerBoxState();
}

class _VideoPlayerBoxState extends State<VideoPlayerBox>
    with WidgetsBindingObserver, RouteAware {
  /// Menjamin hanya 1 video yang berputar pada satu waktu di seluruh layar.
  static VideoPlayerController? _currentlyPlaying;

  VideoPlayerController? _controller;
  ModalRoute<void>? _subscribedRoute;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeVideo();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        videoRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      videoRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    // Otomatis jeda video saat pindah ke halaman baru (mis. Detail Laporan).
    _pauseIfPlaying();
  }

  @override
  void didPop() {
    _pauseIfPlaying();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _pauseIfPlaying();
    }
  }

  void _pauseIfPlaying() {
    final ctrl = _controller;
    if (ctrl != null && _isInitialized && ctrl.value.isPlaying) {
      ctrl.pause();
      if (_currentlyPlaying == ctrl) {
        _currentlyPlaying = null;
      }
      if (mounted) {
        setState(() => _showControls = true);
      }
    }
  }

  @override
  void didUpdateWidget(covariant VideoPlayerBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeController();
      _isInitialized = false;
      _hasError = false;
      _initializeVideo();
    }
  }

  void _disposeController() {
    final ctrl = _controller;
    if (ctrl == null) return;
    if (_currentlyPlaying == ctrl) {
      _currentlyPlaying = null;
    }
    ctrl.dispose();
    _controller = null;
  }

  Future<void> _initializeVideo() async {
    final isNetwork = widget.videoUrl.startsWith('http://') ||
        widget.videoUrl.startsWith('https://');

    try {
      final VideoPlayerController controller;
      if (isNetwork) {
        controller = VideoPlayerController.networkUrl(
          Uri.parse(widget.videoUrl),
        );
      } else if (kIsWeb) {
        controller = VideoPlayerController.networkUrl(
          Uri.parse(widget.videoUrl),
        );
      } else {
        controller = VideoPlayerController.file(
          File(widget.videoUrl),
        );
      }
      _controller = controller;

      await controller.initialize();
      if (!mounted || _controller != controller) {
        controller.dispose();
        return;
      }
      controller.setLooping(true);
      controller.addListener(() {
        if (mounted) setState(() {});
      });

      setState(() {
        _isInitialized = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_subscribedRoute != null) {
      videoRouteObserver.unsubscribe(this);
      _subscribedRoute = null;
    }
    _disposeController();
    super.dispose();
  }

  void _togglePlayPause() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    setState(() {
      if (ctrl.value.isPlaying) {
        ctrl.pause();
        if (_currentlyPlaying == ctrl) _currentlyPlaying = null;
        _showControls = true;
      } else {
        if (_currentlyPlaying != null && _currentlyPlaying != ctrl) {
          _currentlyPlaying!.pause();
        }
        _currentlyPlaying = ctrl;
        ctrl.play();
        _showControls = true;
        // Sembunyikan kontrol otomatis setelah 2 detik saat memutar
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && _controller == ctrl && ctrl.value.isPlaying) {
            setState(() => _showControls = false);
          }
        });
      }
    });
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final effectiveRatio = widget.aspectRatio ??
        (_isInitialized && ctrl != null && ctrl.value.aspectRatio > 0
            ? ctrl.value.aspectRatio
            : 16 / 9);

    return ClipRRect(
      borderRadius: AppRadius.mediumAll,
      child: Container(
        height: widget.height,
        color: const Color(0xFF0F172A),
        child: AspectRatio(
          aspectRatio: effectiveRatio,
          child: _hasError
              ? _buildErrorView()
              : !_isInitialized
                  ? _buildLoadingView()
                  : _buildVideoView(),
        ),
      ),
    );
  }

  Widget _buildVideoView() {
    final ctrl = _controller!;
    final isPlaying = ctrl.value.isPlaying;
    final position = ctrl.value.position;
    final duration = ctrl.value.duration;
    final videoSize = ctrl.value.size;
    final videoWidth = videoSize.width > 0 ? videoSize.width : 16.0;
    final videoHeight = videoSize.height > 0 ? videoSize.height : 9.0;

    return GestureDetector(
      onTap: () {
        setState(() {
          _showControls = !_showControls;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Video player frame dengan FittedBox (BoxFit.cover) agar video 9:16
          // atau rasio lain di-crop proporsional tanpa pernah gepeng.
          Positioned.fill(
            child: ClipRect(
              child: FittedBox(
                fit: widget.fit,
                alignment: Alignment.center,
                child: SizedBox(
                  width: videoWidth,
                  height: videoHeight,
                  child: VideoPlayer(ctrl),
                ),
              ),
            ),
          ),

          // Badge video di kiri atas
          Positioned(
            top: 10,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.videocam_rounded, size: 14, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'VIDEO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Tombol Play/Pause besar di tengah
          if (_showControls || !isPlaying)
            Center(
              child: GestureDetector(
                onTap: _togglePlayPause,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.60),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.8),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),
            ),

          // Kontrol Bar Bawah (Progress bar & Durasi)
          if (_showControls || !isPlaying)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Video progress scrubber
                    VideoProgressIndicator(
                      ctrl,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      colors: const VideoProgressColors(
                        playedColor: HomeColors.primary,
                        bufferedColor: Colors.white30,
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_formatDuration(position)} / ${_formatDuration(duration)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            final isMuted = ctrl.value.volume == 0;
                            ctrl.setVolume(isMuted ? 1.0 : 0.0);
                            setState(() {});
                          },
                          child: Icon(
                            ctrl.value.volume == 0
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: HomeColors.primary,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'Memuat video...',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.redAccent,
            size: 32,
          ),
          const SizedBox(height: 8),
          const Text(
            'Video tidak dapat diputar',
            style: TextStyle(color: Colors.white, fontSize: 12),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              setState(() {
                _hasError = false;
                _isInitialized = false;
              });
              _initializeVideo();
            },
            child: const Text('Coba Lagi', style: TextStyle(color: HomeColors.primary)),
          ),
        ],
      ),
    );
  }
}
