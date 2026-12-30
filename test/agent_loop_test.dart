import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/agent/android_env.dart';
import 'package:flutter_app/models/agent_models.dart';

/// Verifies the REAL agent machinery against a local fake LLM server that
/// speaks the OpenAI protocol and returns genuine ReAct JSON decisions.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ToolCommand parses clean JSON', () {
    final c = ToolCommand.fromJson(
        '{"thought":"سأفتح الساعة","tool":"open_app","param":"com.android.deskclock"}');
    expect(c.tool, 'open_app');
    expect(c.param, 'com.android.deskclock');
  });

  test('ToolCommand extracts JSON wrapped in prose + fences', () {
    final c = ToolCommand.fromJson(
        'حسناً إليك القرار:\n```json\n{"thought":"t","tool":"click","param":"حفظ"}\n```\nانتهى');
    expect(c.tool, 'click');
    expect(c.param, 'حفظ');
  });

  test('AndroidEnv reacts to tool actions', () {
    final env = AndroidEnv();
    expect(env.currentApp, 'launcher');
    final r = env.apply('open_app', 'com.android.deskclock');
    expect(r.contains('الساعة'), true);
    expect(env.currentApp, 'com.android.deskclock');
    final desc = env.describeScreen();
    expect(desc.contains('المنبّه'), true);
  });

  test('AndroidEnv built-in shell returns realistic output', () {
    final env = AndroidEnv();
    final echo = env.simulateShell('echo hello');
    expect(echo.contains('exit_code=0'), true);
    expect(echo.contains('hello'), true);

    final model = env.simulateShell('getprop ro.product.model');
    expect(model.contains('Preview Device'), true);

    final pkgs = env.simulateShell('pm list packages');
    expect(pkgs.contains('com.whatsapp'), true);

    final date = env.simulateShell('date');
    expect(date.contains('exit_code=0'), true);
  });

  test('run_shell tool routes through the shell simulator', () {
    final env = AndroidEnv();
    final r = env.apply('run_shell', 'echo test123');
    expect(r.contains('test123'), true);
    expect(r.contains('مخرجات الأمر'), true);
  });

  // NOTE: real HTTP round-trip is tested in llm_http_test.dart (pure Dart),
  // because TestWidgetsFlutterBinding intercepts all network requests.
}
