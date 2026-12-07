import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../theme/app_tokens.dart';

/// Brand intro played once per cold start. Replace the file at
/// `assets/intro/intro.mp4` (keep the same path / filename) to swap clips.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  static const assetPath = 'assets/intro/intro.mp4';

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  late final VideoPlayerController _controller;
  bool _soundOn = false;
  bool _ready = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.asset(IntroScreen.assetPath)
      ..setLooping(false)
      ..setVolume(0);
    _controller.addListener(_onVideoTick);
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _controller.play();
    }).catchError((Object error, StackTrace stack) {
      debugPrint('Intro video failed to load: $error');
      _complete();
    });
  }

  void _onVideoTick() {
    if (_finished || !_controller.value.isInitialized) return;
    final position = _controller.value.position;
    final duration = _controller.value.duration;
    if (duration > Duration.zero && position >= duration) {
      _complete();
    }
  }

  void _toggleSound() {
    setState(() {
      _soundOn = !_soundOn;
      _controller.setVolume(_soundOn ? 1.0 : 0.0);
    });
  }

  void _complete() {
    if (_finished) return;
    _finished = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.removeListener(_onVideoTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_ready)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _controller.value.size.width,
                height: _controller.value.size.height,
                child: VideoPlayer(_controller),
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: Colors.white70),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              child: Align(
                alignment: Alignment.topLeft,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.35),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: _soundOn ? 'Sound on' : 'Sound off',
                    onPressed: _ready ? _toggleSound : null,
                    icon: Icon(
                      _soundOn ? Icons.volume_up : Icons.volume_off,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.spaceLg),
              child: Align(
                alignment: Alignment.bottomRight,
                child: TextButton(
                  onPressed: _complete,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  // Locale-independent label (ja/en/ko all use English SKIP).
                  child: const Text(
                    'SKIP',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
