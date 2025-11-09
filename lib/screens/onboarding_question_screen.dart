import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
            width: 96,
            height: 96,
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
    final notifier = ref.read(onboardingProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios)),
        title: SizedBox(
          height: 26,
          child: CustomPaint(
            painter: _WaveProgressPainter(progress: 0.66), // example progress
            size: const Size(double.infinity, 26),
          ),
        ),
        actions: [IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('02', style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 8),
            const Text(
              "Why do you want to host with us?",
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            const Text(
              "Tell us about your intent and what motivates you to create experiences.",
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 16),

            // multiline textfield (600 chars)
            TextField(
              controller: _textController,
              maxLines: 6,
              maxLength: 600,
              style: const TextStyle(color: Colors.white70),
              decoration: InputDecoration(
                hintText: '/ Start typing here',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.grey[900],
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),

            const SizedBox(height: 14),

            // if recording or recorded show middle area with waveform & controls
            if (state.audioStatus == RecordingStatus.recording) ...[
              // live waveform + timer
              Row(
                children: [
                  const Icon(Icons.mic, color: Colors.white),
                  const SizedBox(width: 10),
                  const Text('Recording Audio...', style: TextStyle(color: Colors.white70)),
                  const Spacer(),
                  // show elapsed maybe from recorder
                  // placeholder timer
                  Text('00:00', style: TextStyle(color: Colors.grey[400])),
                ],
              ),
              const SizedBox(height: 8),
              _liveWaveform(),
              const SizedBox(height: 12),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: () async {
                      // cancel recording
                      await cancelRecording();
                    },
                    icon: const Icon(Icons.cancel),
                    label: const Text('Cancel'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await stopAudioRecording(save: true);
                    },
                    icon: const Icon(Icons.check),
                    label: const Text('Save'),
                  ),
                ],
              ),
            ] else if (state.audioStatus == RecordingStatus.recorded) ...[
              // show recorded audio preview with static waveform & delete
              Row(
                children: [
                  const Icon(Icons.mic, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text('Audio recorded', style: TextStyle(color: Colors.white)),
                  const Spacer(),
                  Text(_formatDuration(state.audioDuration), style: TextStyle(color: Colors.grey[400])),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () async {
                      await deleteAudio();
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _staticWaveformPreview(),
            ] else if (state.videoStatus == RecordingStatus.recording) ...[
              // show placeholder while recording video
              Row(
                children: [
                  const Icon(Icons.videocam, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text('Recording video...', style: TextStyle(color: Colors.white70)),
                  const Spacer(),
                  IconButton(
                    onPressed: () async {
                      // stop video
                      await stopVideoRecording();
                    },
                    icon: const Icon(Icons.stop, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // show camera preview if available
              if (_cameraController != null && _cameraController!.value.isInitialized)
                SizedBox(height: 120, child: CameraPreview(_cameraController!))
              else
                Container(height: 120, color: Colors.grey[850]),
            ] else if (state.videoStatus == RecordingStatus.recorded) ...[
              Row(
                children: [
                  const Icon(Icons.videocam, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text('Video recorded', style: TextStyle(color: Colors.white)),
                  const Spacer(),
                  IconButton(
                    onPressed: () async {
                      // delete video
                      await deleteVideo();
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized)
                SizedBox(height: 120, child: VideoPlayer(_videoPlayerController!))
              else
                Container(height: 120, color: Colors.grey[850]),
            ] else ...[
              // bottom controls when nothing recorded
              const SizedBox(height: 8),
              Row(
                children: [
                  // Audio record button
                  ElevatedButton(
                    onPressed: () async {
                      // start recording audio
                      await startAudioRecording();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[850],
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    child: Row(children: const [Icon(Icons.mic), SizedBox(width: 8), Text('Record Audio')]),
                  ),
                  const SizedBox(width: 10),
                  // Video record button
                  ElevatedButton(
                    onPressed: () async {
                      await startVideoRecording();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[850],
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    child: Row(children: const [Icon(Icons.videocam), SizedBox(width: 8), Text('Record Video')]),
                  ),
                  const Spacer(),
                  // Next Button (disabled until either text or audio/video present)
                  ElevatedButton(
                    onPressed:
                        (state.text.trim().isNotEmpty ||
                            state.audioStatus == RecordingStatus.recorded ||
                            state.videoStatus == RecordingStatus.recorded)
                        ? () {
                            // proceed: log state / submit
                            debugPrint('Submit: ${state.text}, audio: ${state.audioFile}, video: ${state.videoFile}');
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          (state.text.trim().isNotEmpty ||
                              state.audioStatus == RecordingStatus.recorded ||
                              state.videoStatus == RecordingStatus.recorded)
                          ? Colors.white.withOpacity(0.06)
                          : Colors.grey[900],
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                    ),
                    child: const Row(children: [Text('Next'), SizedBox(width: 6), Icon(Icons.arrow_forward_ios, size: 14)]),
                  ),
                ],
              ),
            ],

            const Spacer(),
          ],
        ),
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
