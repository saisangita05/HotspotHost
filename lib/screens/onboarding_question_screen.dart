import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';

import '../providers/onboarding_providers.dart';

class OnboardingQuestionScreen extends ConsumerStatefulWidget {
  const OnboardingQuestionScreen({super.key});

  @override
  ConsumerState<OnboardingQuestionScreen> createState() => _OnboardingQuestionScreenState();
}

class _OnboardingQuestionScreenState extends ConsumerState<OnboardingQuestionScreen> {
  final _textController = TextEditingController();
  final _recorder = AudioRecorder();
  Timer? _meterTimer;
  double _currentLevel = 0.0;
  List<double> _waveSamples = [];

  // camera & video
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  VideoPlayerController? _videoPlayerController;

  @override
  void initState() {
    super.initState();
    _initCameras();
    _textController.addListener(() {
      ref.read(onboardingProvider.notifier).setText(_textController.text);
    });
  }

  Future<void> _initCameras() async {
    try {
      _cameras = await availableCameras();
    } catch (e) {
      // ignore
    }
  }

  // ------------- AUDIO RECORDING ----------------
  Future<void> startAudioRecording() async {
    final hasPermission = await AudioRecorder().hasPermission();
    if (!hasPermission) return;
    final dir = await getTemporaryDirectory();
    final filePath = '${dir.path}/onboarding_audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000, sampleRate: 44100), path: filePath);

    ref.read(onboardingProvider.notifier).setAudioRecording(RecordingStatus.recording);

    // start meter timer for waveform animation
    _meterTimer?.cancel();
    _waveSamples.clear();
    _meterTimer = Timer.periodic(const Duration(milliseconds: 120), (_) async {
      // record package supports amplitude via getAmplitude
      try {
        final amp = await _recorder.getAmplitude(); // returns Amplitude with current value
        // map to 0-1
        final double level = (amp.current ?? 0) / (amp.max ?? 1);
        setState(() => _currentLevel = level.clamp(0.0, 1.0));
        // store recent samples for static waveform after stop
        _waveSamples.add(level);
        if (_waveSamples.length > 120) _waveSamples.removeAt(0);
      } catch (e) {
        // fallback: random small variations
        setState(() => _currentLevel = math.Random().nextDouble() * 0.6);
      }
    });
  }

  Future<void> stopAudioRecording({bool save = true}) async {
    _meterTimer?.cancel();
    try {
      final path = await _recorder.stop();
      final duration = await _getAudioDuration(path);
      if (save && path != null) {
        ref.read(onboardingProvider.notifier).setAudioRecording(RecordingStatus.recorded, duration: duration, file: File(path));
        // fill more samples for waveform visualization
        if (_waveSamples.isEmpty) {
          _waveSamples = List.generate((duration.inMilliseconds / 120).ceil(), (_) => 0.4 + math.Random().nextDouble() * 0.4);
        }
      } else {
        ref.read(onboardingProvider.notifier).clearAudio();
      }
    } catch (e) {
      ref.read(onboardingProvider.notifier).clearAudio();
    }
    setState(() => _currentLevel = 0.0);
  }

  Future<Duration> _getAudioDuration(String? path) async {
    if (path == null) return Duration.zero;
    // naive approach: use File length as estimation or ignore; better approach requires flutter_sound or audio players
    // We'll store zero or estimate (playback not required).
    return Duration.zero;
  }

  // cancel recording
  Future<void> cancelRecording() async {
    await _recorder.stop();
    _meterTimer?.cancel();
    ref.read(onboardingProvider.notifier).clearAudio();
    setState(() => _currentLevel = 0.0);
  }

  // -------------- VIDEO RECORDING ----------------
  Future<void> startVideoRecording() async {
    if (_cameras == null || _cameras!.isEmpty) {
      await _initCameras();
    }
    if (_cameraController == null && _cameras != null && _cameras!.isNotEmpty) {
      final cam = _cameras!.first;
      _cameraController = CameraController(cam, ResolutionPreset.medium, enableAudio: true);
      try {
        await _cameraController!.initialize();
      } catch (e) {
        // ignore
        return;
      }
    }
    if (_cameraController != null && !_cameraController!.value.isRecordingVideo) {
      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/onboarding_video_${DateTime.now().millisecondsSinceEpoch}.mp4';
      try {
        await _cameraController!.startVideoRecording();
        ref.read(onboardingProvider.notifier).setVideoRecording(RecordingStatus.recording);
      } catch (e) {
        // ignore
      }
    }
  }

  Future<void> stopVideoRecording() async {
    if (_cameraController != null && _cameraController!.value.isRecordingVideo) {
      try {
        final XFile file = await _cameraController!.stopVideoRecording();
        final savedFile = File(file.path);
        ref.read(onboardingProvider.notifier).setVideoRecording(RecordingStatus.recorded, file: savedFile);
        // initialize video player if wanted (optional)
        _videoPlayerController?.dispose();
        _videoPlayerController = VideoPlayerController.file(savedFile);
        await _videoPlayerController!.initialize();
      } catch (e) {
        // ignore
      }
    }
  }

  Future<void> deleteVideo() async {
    final st = ref.read(onboardingProvider);
    if (st.videoFile != null && await st.videoFile!.exists()) {
      try {
        await st.videoFile!.delete();
      } catch (e) {}
    }
    await _videoPlayerController?.dispose();
    _videoPlayerController = null;
    ref.read(onboardingProvider.notifier).clearVideo();
  }

  Future<void> deleteAudio() async {
    final st = ref.read(onboardingProvider);
    if (st.audioFile != null && await st.audioFile!.exists()) {
      try {
        await st.audioFile!.delete();
      } catch (e) {}
    }
    ref.read(onboardingProvider.notifier).clearAudio();
  }

  @override
  void dispose() {
    _meterTimer?.cancel();
    _recorder.dispose();
    _cameraController?.dispose();
    _videoPlayerController?.dispose();
    _textController.dispose();
    super.dispose();
  }

  // ---------- UI Helpers: waveform painter ----------
  Widget _liveWaveform() {
    // animated bars based on _currentLevel
    return SizedBox(
      height: 44,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(20, (i) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 6,
            height: 44,
            decoration: BoxDecoration(color: const Color(0xFF9196FF), borderRadius: BorderRadius.circular(3)),
          );
        }),
      ),
    );
  }

  Widget _staticWaveformPreview() {
    final samples = _waveSamples.isNotEmpty ? _waveSamples : List.generate(30, (_) => 0.3 + math.Random().nextDouble() * 0.5);
    return SizedBox(
      height: 44,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(samples.length, (i) {
          final v = (samples[i] * 36).clamp(4.0, 44.0);
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 6,
            height: v,
            decoration: BoxDecoration(color: const Color(0xFF9196FF), borderRadius: BorderRadius.circular(3)),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
        ),
        title: Container(
          height: 4,
          margin: const EdgeInsets.symmetric(horizontal: 40),
          child: CustomPaint(painter: _WaveProgressPainter(progress: 0.66), size: const Size(double.infinity, 4)),
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white, size: 22),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 70),
                  const Text("02", style: TextStyle(color: Colors.grey, fontSize: 14)),
                  const SizedBox(height: 8),
                  const Text(
                    "Why do you want to host with\nus?",
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600, height: 1.3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "Tell us about your intent and what motivates you to\ncreate experiences.",
                    style: TextStyle(color: Colors.grey[500], fontSize: 14, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    height: 320,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(12)),
                    child: TextField(
                      controller: _textController,
                      maxLines: null,
                      maxLength: 600,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: '/ Start typing here',
                        hintStyle: TextStyle(color: Colors.grey[700], fontSize: 15),
                        border: InputBorder.none,
                        counterText: '',
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.black,
              border: Border(top: BorderSide(color: Colors.grey[900]!, width: 1)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  // Combined icons container with divider
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF020202),
                      border: Border.all(
                        color: const Color(0xFF454444), // light grey border
                        width: 0.5,
                      ),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Row(
                      children: [
                        // Microphone button
                        GestureDetector(
                          onTap: () async {
                            if (state.audioStatus == RecordingStatus.recording) {
                              await stopAudioRecording();
                            } else {
                              await startAudioRecording();
                            }
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.center,
                            child: const Icon(Icons.mic_none_outlined, color: Colors.white, size: 22),
                          ),
                        ),
                        GestureDetector(
                          onTap: () async {
                            if (state.videoStatus == RecordingStatus.recording) {
                              await stopVideoRecording();
                            } else {
                              await startVideoRecording();
                            }
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.center,
                            child: const Icon(Icons.videocam_outlined, color: Colors.white, size: 22),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // Next button
                  GestureDetector(
                    onTap: () {
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 85, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0A0A),
                        border: Border.all(color: const Color(0xFF454444), width: 0.5),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Text(
                            'Next',
                            style: TextStyle(color: Color(0xFF666666), fontSize: 15, fontWeight: FontWeight.w500),
                          ),
                          SizedBox(width: 8),
                          Icon(LucideIcons.arrowBigRightDash, color: Color(0xFF666666), size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final mm = d.inMinutes.toString().padLeft(2, '0');
    final ss = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}

/// Simple wave painter for appbar progress (reuse from previous)
class _WaveProgressPainter extends CustomPainter {
  final double progress;

  _WaveProgressPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final wavePaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final bluePaint = Paint()
      ..color = const Color(0xFF9196FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final path = Path();
    const double amplitude = 4.0;
    const double wavelength = 16.0;
    final centerY = size.height / 2;
    for (double x = 0; x <= size.width; x += 1) {
      final y = centerY + amplitude * math.sin((x / wavelength) * 2 * math.pi);
      if (x == 0)
        path.moveTo(x, y);
      else
        path.lineTo(x, y);
    }
    canvas.drawPath(path, wavePaint);
    final progressWidth = size.width * progress;
    final progressPath = Path();
    for (double x = 0; x <= progressWidth; x += 1) {
      final y = centerY + amplitude * math.sin((x / wavelength) * 2 * math.pi);
      if (x == 0)
        progressPath.moveTo(x, y);
      else
        progressPath.lineTo(x, y);
    }
    canvas.drawPath(progressPath, bluePaint);
  }

  @override
  bool shouldRepaint(covariant _WaveProgressPainter oldDelegate) => oldDelegate.progress != progress;
}
