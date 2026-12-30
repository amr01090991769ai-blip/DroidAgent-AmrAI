import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/ai/llm_service.dart';
import 'package:flutter_app/models/agent_models.dart';
import 'package:flutter_app/models/llm_models.dart';

/// Pure network round-trip test (NO TestWidgetsFlutterBinding) so real HTTP
/// actually happens against a local fake OpenAI-compatible server.
void main() {
  test('LlmService real HTTP round-trip returns parsed ReAct command',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final resp = {
        'choices': [
          {
            'message': {
              'role': 'assistant',
              'content':
                  '{"thought":"سأفتح الساعة","tool":"open_app","param":"com.android.deskclock"}'
            }
          }
        ]
      };
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(resp));
      await req.response.close();
    });

    final config = ModelConfig(
      id: 't1',
      name: 'Fake',
      provider: LlmProvider.custom,
      apiKeys: const ['test-key'],
      modelId: 'fake-model',
      baseUrl: 'http://127.0.0.1:${server.port}',
    );

    final res = await const LlmService()
        .chat(config: config, messages: const [ChatMessage('user', 'ابدأ')]);
    expect(res.ok, true, reason: res.error);
    final cmd = ToolCommand.fromJson(res.content);
    expect(cmd.tool, 'open_app');
    expect(cmd.param, 'com.android.deskclock');
    expect(res.latencyMs, isNotNull);

    await server.close(force: true);
  });
}
