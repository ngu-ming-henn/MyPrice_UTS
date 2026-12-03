import 'package:speech_to_text/speech_to_text.dart';

/// The phone's own speech recogniser (Android's, free, English and Malay).
/// Only the AssistantViewModel uses it; Views never touch the microphone.
class SpeechService {
  final _speech = SpeechToText();
  List<LocaleName>? _locales;
  void Function()? _onStopped;
  void Function(String error)? _onError;

  /// Asks for the microphone the first time. False when the phone has no
  /// speech recogniser or the student said no.
  Future<bool> init() async {
    final ok = await _speech.initialize(
      onStatus: (status) {
        if (status == SpeechToText.doneStatus ||
            status == SpeechToText.notListeningStatus) {
          _onStopped?.call();
        }
      },
      onError: (e) => _onError?.call(e.errorMsg),
    );
    if (ok) _locales ??= await _speech.locales();
    return ok;
  }

  /// Malaysian English or Malay when the phone has it, otherwise the phone's
  /// own language (null).
  String? _localeFor(String languageCode) {
    final ids = [for (final l in _locales ?? const <LocaleName>[]) l.localeId];
    final wanted = languageCode == 'ms'
        ? ['ms_MY', 'ms-MY', 'ms']
        : ['en_MY', 'en-MY', 'en_GB', 'en-GB', 'en_US', 'en-US'];
    for (final id in wanted) {
      for (final have in ids) {
        if (have.toLowerCase().startsWith(id.toLowerCase())) return have;
      }
    }
    return null;
  }

  /// Listens until the student stops talking (or 20 s). [onWords] gets the
  /// words so far, with [done] on the last call; [onLevel] the loudness
  /// (0..1) for the wave.
  Future<void> listen({
    required String languageCode,
    required void Function(String words, bool done) onWords,
    required void Function(double level) onLevel,
    required void Function() onStopped,
    required void Function(String error) onError,
  }) async {
    _onStopped = onStopped;
    _onError = onError;
    await _speech.listen(
      onResult: (r) => onWords(r.recognizedWords, r.finalResult),
      // Android reports about -2..10 dB.
      onSoundLevelChange: (db) => onLevel(((db + 2) / 12).clamp(0.0, 1.0)),
      listenOptions: SpeechListenOptions(
        localeId: _localeFor(languageCode),
        listenMode: ListenMode.search,
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> stop() => _speech.stop();
}
