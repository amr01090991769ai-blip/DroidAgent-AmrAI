import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/llm_models.dart';

/// Message role for chat conversations.
class ChatMessage {
  final String role; // 'system' | 'user' | 'assistant'
  final String content;
  const ChatMessage(this.role, this.content);
}

/// A single, real, working LLM client that speaks to Gemini / OpenAI /
/// OpenRouter / Groq / any OpenAI-compatible endpoint over HTTP.
///
/// This is NOT a simulation — it performs live network requests and returns
/// the model's actual response.
class LlmService {
  const LlmService();

  Future<LlmResult> chat({
    required ModelConfig config,
    required List<ChatMessage> messages,
    double temperature = 0.4,
    int maxTokens = 1024,
  }) async {
    if (config.apiKey.trim().isEmpty) {
      return LlmResult(ok: false, error: 'مفتاح API فارغ');
    }
    final sw = Stopwatch()..start();
    try {
      final LlmResult r;
      if (config.provider == LlmProvider.gemini) {
        r = await _callGemini(config, messages, temperature, maxTokens);
      } else {
        // OpenAI, OpenRouter, Groq and custom all share the OpenAI schema
        r = await _callOpenAiCompatible(config, messages, temperature, maxTokens);
      }
      sw.stop();
      return LlmResult(
          ok: r.ok,
          content: r.content,
          error: r.error,
          statusCode: r.statusCode,
          latencyMs: sw.elapsedMilliseconds);
    } catch (e) {
      sw.stop();
      return LlmResult(
          ok: false, error: e.toString(), latencyMs: sw.elapsedMilliseconds);
    }
  }

  /// Quick connectivity check — sends a tiny prompt.
  Future<LlmResult> testConnection(ModelConfig config) {
    return chat(
      config: config,
      messages: const [
        ChatMessage('user',
            'قل كلمة "متصل" فقط بدون أي شيء آخر للتأكد من الاتصال.'),
      ],
      maxTokens: 32,
    );
  }

  // ---------------------------------------------------------------- Gemini
  Future<LlmResult> _callGemini(ModelConfig c, List<ChatMessage> msgs,
      double temp, int maxTokens) async {
    final base = c.baseUrl.isNotEmpty
        ? c.baseUrl
        : 'https://generativelanguage.googleapis.com/v1beta';
    final model = c.modelId.isEmpty ? 'gemini-1.5-flash-latest' : c.modelId;
    final uri =
        Uri.parse('$base/models/$model:generateContent?key=${c.apiKey}');

    // Gemini uses system_instruction + contents(role user/model)
    final systemMsg =
        msgs.where((m) => m.role == 'system').map((m) => m.content).join('\n');
    final contents = msgs
        .where((m) => m.role != 'system')
        .map((m) => {
              'role': m.role == 'assistant' ? 'model' : 'user',
              'parts': [
                {'text': m.content}
              ]
            })
        .toList();

    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': {
        'temperature': temp,
        'maxOutputTokens': maxTokens,
      },
    };
    if (systemMsg.trim().isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [
          {'text': systemMsg}
        ]
      };
    }

    final resp = await http
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body))
        .timeout(const Duration(seconds: 45));

    if (resp.statusCode != 200) {
      return LlmResult(
          ok: false, error: _extractError(resp), statusCode: resp.statusCode);
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    final text = decoded['candidates']?[0]?['content']?['parts']?[0]?['text']
        ?.toString();
    if (text == null) {
      // maybe blocked
      final reason =
          decoded['candidates']?[0]?['finishReason']?.toString() ?? 'رد فارغ';
      return LlmResult(ok: false, error: 'لا يوجد نص في الرد ($reason)');
    }
    return LlmResult(ok: true, content: text.trim());
  }

  // -------------------------------------------------- OpenAI-compatible
  Future<LlmResult> _callOpenAiCompatible(ModelConfig c,
      List<ChatMessage> msgs, double temp, int maxTokens) async {
    String base;
    switch (c.provider) {
      case LlmProvider.openai:
        base = 'https://api.openai.com/v1';
        break;
      case LlmProvider.openrouter:
        base = 'https://openrouter.ai/api/v1';
        break;
      case LlmProvider.groq:
        base = 'https://api.groq.com/openai/v1';
        break;
      default:
        base = c.baseUrl.isNotEmpty ? c.baseUrl : 'https://api.openai.com/v1';
    }
    if (c.baseUrl.isNotEmpty && c.provider == LlmProvider.custom) {
      base = c.baseUrl;
    }
    final uri = Uri.parse('$base/chat/completions');

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${c.apiKey}',
    };
    if (c.provider == LlmProvider.openrouter) {
      headers['HTTP-Referer'] = 'https://droidagent.app';
      headers['X-Title'] = 'DroidAgent';
    }

    final body = jsonEncode({
      'model': c.modelId,
      'messages': msgs
          .map((m) => {'role': m.role, 'content': m.content})
          .toList(),
      'temperature': temp,
      'max_tokens': maxTokens,
    });

    final resp = await http
        .post(uri, headers: headers, body: body)
        .timeout(const Duration(seconds: 45));

    if (resp.statusCode != 200) {
      return LlmResult(
          ok: false, error: _extractError(resp), statusCode: resp.statusCode);
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    final text =
        decoded['choices']?[0]?['message']?['content']?.toString();
    if (text == null) {
      return LlmResult(ok: false, error: 'رد فارغ من الخادم');
    }
    return LlmResult(ok: true, content: text.trim());
  }

  String _extractError(http.Response resp) {
    try {
      final j = jsonDecode(utf8.decode(resp.bodyBytes));
      final msg = j['error']?['message'] ?? j['error']?.toString() ?? resp.body;
      return 'HTTP ${resp.statusCode}: $msg';
    } catch (_) {
      return 'HTTP ${resp.statusCode}: ${resp.body}';
    }
  }
}
