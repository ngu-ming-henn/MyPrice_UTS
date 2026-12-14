import 'package:firebase_ai/firebase_ai.dart';

import '../models/ai_brief.dart';

/// 🤖 Gemini through Firebase AI Logic (the Gemini Developer API's free
/// tier, no server and no key in the app): answers what the assistant on
/// the phone does not know.
class ChatAiService {
  ChatAiService({this.models = defaultModels});

  /// Tried in this order: when one is not available or has used its free
  /// requests for the day, the next one answers.
  static const defaultModels = ['gemini-3.5-flash-lite', 'gemini-3.8-flash'];

  final List<String> models;

  /// Gemini's reply to [question], told [brief] first and the chat so far
  /// ([history], oldest first). Null when it gave no text (e.g. blocked).
  /// Throws when no model could answer (offline, free limit reached).
  Future<String?> reply({
    required String brief,
    required List<ChatLine> history,
    required String question,
  }) async {
    final prompt = [
      for (final line in history)
        line.fromStudent
            ? Content.text(line.text)
            : Content.model([TextPart(line.text)]),
      Content.text(question),
    ];
    Object? failure;
    for (final name in models) {
      final model = FirebaseAI.googleAI().generativeModel(
        model: name,
        systemInstruction: Content.system(brief),
        generationConfig: GenerationConfig(temperature: 0.6),
      );
      try {
        final response = await model
            .generateContent(prompt)
            .timeout(const Duration(seconds: 25));
        final text = response.text;
        return text == null || text.trim().isEmpty ? null : plainReply(text);
      } on FirebaseAIException catch (e) {
        failure = e; // this model cannot answer now: try the next one
      }
    }
    throw failure ?? StateError('No AI model to ask.');
  }
}
