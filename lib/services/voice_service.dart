// Voice read-out (text-to-speech) and voice input (speech-to-text) for mood
// prompts and hands-free cooking (F3.2, F5.3). Everything degrades
// gracefully if the microphone permission is refused.

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  VoiceService();

  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();
  bool _ttsReady = false;
  bool? _sttAvailable;

  final ValueNotifier<bool> speaking = ValueNotifier(false);
  final ValueNotifier<bool> listening = ValueNotifier(false);
  final ValueNotifier<double> soundLevel = ValueNotifier(0);

  void Function()? _onListenDone;

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      if (Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playAndRecord,
          [
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.duckOthers,
          ],
          IosTextToSpeechAudioMode.voicePrompt,
        );
      }
      await _tts.setSpeechRate(Platform.isIOS ? 0.5 : 0.9);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setStartHandler(() => speaking.value = true);
      _tts.setCompletionHandler(() => speaking.value = false);
      _tts.setCancelHandler(() => speaking.value = false);
      _tts.setErrorHandler((_) => speaking.value = false);
    } catch (e) {
      debugPrint('TTS init failed: $e');
    }
  }

  Future<void> speak(String text) async {
    await _initTts();
    try {
      if (listening.value) await stopListening();
      await _tts.stop();
      speaking.value = true;
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak failed: $e');
    } finally {
      speaking.value = false;
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
    speaking.value = false;
  }

  /// Initialises speech recognition, asking for microphone permission.
  Future<bool> ensureListeningAvailable() async {
    if (_sttAvailable == true) return true;
    try {
      _sttAvailable = await _stt.initialize(
        onStatus: (s) {
          final active = s == SpeechToText.listeningStatus;
          listening.value = active;
          if (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus) {
            final cb = _onListenDone;
            _onListenDone = null;
            cb?.call();
          }
        },
        onError: (e) {
          listening.value = false;
          final cb = _onListenDone;
          _onListenDone = null;
          cb?.call();
        },
      );
    } catch (e) {
      debugPrint('STT init failed: $e');
      _sttAvailable = false;
    }
    return _sttAvailable!;
  }

  /// Listens once. [onWords] receives partial and final transcripts.
  Future<bool> listen({
    required void Function(String words, bool isFinal) onWords,
    void Function()? onDone,
    Duration listenFor = const Duration(seconds: 20),
    Duration pauseFor = const Duration(seconds: 3),
    bool commands = false,
  }) async {
    if (!await ensureListeningAvailable()) return false;
    if (speaking.value) await stopSpeaking();
    _onListenDone = onDone;
    try {
      await _stt.listen(
        onResult: (SpeechRecognitionResult r) => onWords(r.recognizedWords, r.finalResult),
        onSoundLevelChange: (l) => soundLevel.value = l,
        listenOptions: SpeechListenOptions(
          listenFor: listenFor,
          pauseFor: pauseFor,
          partialResults: true,
          cancelOnError: true,
          listenMode: commands ? ListenMode.confirmation : ListenMode.dictation,
        ),
      );
      listening.value = true;
      return true;
    } catch (e) {
      debugPrint('STT listen failed: $e');
      listening.value = false;
      return false;
    }
  }

  Future<void> stopListening() async {
    _onListenDone = null;
    try {
      await _stt.stop();
    } catch (_) {}
    listening.value = false;
  }

  void dispose() {
    speaking.dispose();
    listening.dispose();
    soundLevel.dispose();
  }
}

/// Voice commands understood in cooking mode (F5.3).
enum VoiceCommand { next, back, repeat, startTimer, pauseTimer, ingredients, finish, question }

VoiceCommand parseVoiceCommand(String words) {
  final w = words.toLowerCase().trim();
  bool has(List<String> xs) => xs.any((x) => RegExp('\\b$x\\b').hasMatch(w));
  if (w.split(' ').length > 4 && (w.contains('?') || has(['how', 'what', 'why', 'can', 'should', 'is it', 'too']))) {
    return VoiceCommand.question;
  }
  if (has(['finish', 'finished', 'all done'])) return VoiceCommand.finish;
  if (has(['next', 'continue', 'done', 'go on', 'forward'])) return VoiceCommand.next;
  if (has(['back', 'previous', 'go back', 'last step'])) return VoiceCommand.back;
  if (has(['repeat', 'again', 'say that', 'read'])) return VoiceCommand.repeat;
  if (has(['start timer', 'start the timer', 'timer', 'start'])) {
    if (has(['stop', 'pause'])) return VoiceCommand.pauseTimer;
    return VoiceCommand.startTimer;
  }
  if (has(['pause', 'stop', 'hold on', 'wait'])) return VoiceCommand.pauseTimer;
  if (has(['ingredients', 'what do i need'])) return VoiceCommand.ingredients;
  return VoiceCommand.question;
}
