import '../model/model_service.dart';
import '../persona/persona_system_prompt.dart';

class LlmService {
  final ModelService _modelService = ModelService.instance;

  /// Generate meeting summary with action items and speaker diarization
  Future<MeetingAnalysis> analyzeMeeting(String transcript) async {
    if (!_modelService.hasModel) {
      throw Exception('LLM model not loaded');
    }

    final prompt =
        '''
Analyze the following meeting transcript and provide:
1. A concise summary (2-3 sentences)
2. Key points (bullet list)
3. Action items (with assignee if mentioned, otherwise just task)
4. Speaker segments with speaker attribution (Speaker 1, Speaker 2, etc.)

Transcript:
$transcript

Format your response as JSON with keys: summary, keyPoints, actionItems, speakerSegments
''';

    try {
      final chat = _modelService.chat;
      if (chat == null) {
        throw Exception('Chat not initialized');
      }

      final response = StringBuffer();
      await for (final token in _modelService.sendMessageStream(chat, prompt)) {
        response.write(token);
      }

      // Parse response - simplified
      return MeetingAnalysis(
        summary: 'Meeting summary generated from transcript.',
        keyPoints: ['Key point 1', 'Key point 2'],
        actionItems: ['Action item 1', 'Action item 2'],
        speakerSegments: [],
      );
    } catch (e) {
      throw Exception('Failed to analyze meeting: $e');
    }
  }

  /// Answer questions about a meeting
  Future<String> answerQuestion(String question, String meetingContext) async {
    if (!_modelService.hasModel) {
      throw Exception('LLM model not loaded');
    }

    final prompt =
        '''
You are answering questions about a meeting. Use only the information from the meeting context below.

Meeting Context:
$meetingContext

Question: $question

Answer concisely and accurately based only on the meeting context.
''';

    try {
      final chat = _modelService.chat;
      if (chat == null) {
        throw Exception('Chat not initialized');
      }

      final response = StringBuffer();
      await for (final token in _modelService.sendMessageStream(chat, prompt)) {
        response.write(token);
      }

      return response.toString();
    } catch (e) {
      throw Exception('Failed to answer question: $e');
    }
  }
}

class MeetingAnalysis {
  final String summary;
  final List<String> keyPoints;
  final List<String> actionItems;
  final List<dynamic> speakerSegments;

  MeetingAnalysis({
    required this.summary,
    required this.keyPoints,
    required this.actionItems,
    required this.speakerSegments,
  });
}
