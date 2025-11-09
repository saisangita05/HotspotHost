import 'dart:io';

import 'package:flutter_riverpod/legacy.dart';

enum RecordingStatus { idle, recording, recorded }

class OnboardingState {
  final String text;
  final RecordingStatus audioStatus;
  final Duration audioDuration;
  final File? audioFile;
  final RecordingStatus videoStatus;
  final File? videoFile;

  OnboardingState({
    this.text = '',
    this.audioStatus = RecordingStatus.idle,
    this.audioDuration = Duration.zero,
    this.audioFile,
    this.videoStatus = RecordingStatus.idle,
    this.videoFile,
  });

  OnboardingState copyWith({
    String? text,
    RecordingStatus? audioStatus,
    Duration? audioDuration,
    File? audioFile,
    RecordingStatus? videoStatus,
    File? videoFile,
  }) {
    return OnboardingState(
      text: text ?? this.text,
      audioStatus: audioStatus ?? this.audioStatus,
      audioDuration: audioDuration ?? this.audioDuration,
      audioFile: audioFile ?? this.audioFile,
      videoStatus: videoStatus ?? this.videoStatus,
      videoFile: videoFile ?? this.videoFile,
    );
  }
}

class OnboardingNotifier extends StateNotifier<OnboardingState> {
  OnboardingNotifier() : super(OnboardingState());

  void setText(String t) => state = state.copyWith(text: t);

  void setAudioRecording(RecordingStatus s, {Duration? duration, File? file}) {
    state = state.copyWith(audioStatus: s, audioDuration: duration, audioFile: file);
  }

  void setVideoRecording(RecordingStatus s, {File? file}) {
    state = state.copyWith(videoStatus: s, videoFile: file);
  }

  void clearAudio() => state = state.copyWith(audioStatus: RecordingStatus.idle, audioDuration: Duration.zero, audioFile: null);

  void clearVideo() => state = state.copyWith(videoStatus: RecordingStatus.idle, videoFile: null);
}

final onboardingProvider = StateNotifierProvider<OnboardingNotifier, OnboardingState>((ref) {
  return OnboardingNotifier();
});
