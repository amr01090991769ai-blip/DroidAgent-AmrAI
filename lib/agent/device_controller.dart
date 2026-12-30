import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/agent_models.dart';
import 'android_env.dart';

/// Bridges the Dart agent to the REAL device via a platform MethodChannel.
///
/// On a real Android device this executes genuine accessibility actions
/// (click/type/swipe/open_app) and reads the live screen tree.
///
/// On web / desktop (where the channel is unavailable) it transparently
/// falls back to the in-app [AndroidEnv] simulator so the agent loop, model
/// reasoning and UI remain fully functional for preview and testing.
class DeviceController {
  static const MethodChannel _ch = MethodChannel('com.droidagent/bridge');

  final AndroidEnv _sim = AndroidEnv();

  /// True only on a real Android platform where the channel exists.
  bool get isNativeAvailable => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  AndroidEnv get sim => _sim;

  // -------------------------------------------------------- permissions
  Future<bool> isAccessibilityEnabled() async {
    if (!isNativeAvailable) return true; // preview: treat as granted
    try {
      return await _ch.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isOverlayGranted() async {
    if (!isNativeAvailable) return true;
    try {
      return await _ch.invokeMethod<bool>('isOverlayGranted') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    if (!isNativeAvailable) return;
    try {
      await _ch.invokeMethod('openAccessibilitySettings');
    } catch (_) {}
  }

  Future<void> openOverlaySettings() async {
    if (!isNativeAvailable) return;
    try {
      await _ch.invokeMethod('openOverlaySettings');
    } catch (_) {}
  }

  Future<void> startFloating() async {
    if (!isNativeAvailable) return;
    try {
      await _ch.invokeMethod('startFloating');
    } catch (_) {}
  }

  Future<void> stopFloating() async {
    if (!isNativeAvailable) return;
    try {
      await _ch.invokeMethod('stopFloating');
    } catch (_) {}
  }

  /// Pushes a live status update to the floating overlay window that sits
  /// OUTSIDE the app (above every other screen). [state] is one of
  /// running | done | error | idle.
  Future<void> updateFloating({
    String? title,
    required String step,
    String state = 'running',
  }) async {
    if (!isNativeAvailable) return;
    try {
      await _ch.invokeMethod('updateFloating', {
        'title': title,
        'step': step,
        'state': state,
      });
    } catch (_) {}
  }

  /// Registers a callback invoked when the user taps "Stop" on the floating
  /// overlay (native side calls `onStopRequested`).
  void setStopHandler(void Function() onStop) {
    if (!isNativeAvailable) return;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onStopRequested') onStop();
      return null;
    });
  }

  // -------------------------------------------------------- device context
  /// Returns the REAL device context (accurate time/date/battery/timezone).
  /// This is what fixes the "wrong time" problem — the agent is always told
  /// the actual current time instead of guessing from the screen.
  Future<DeviceContext> deviceContext() async {
    final now = DateTime.now();
    if (!isNativeAvailable) {
      // preview: still give the model the REAL current time of the host
      return DeviceContext(
        datetime: now,
        weekday: _arabicWeekday(now.weekday),
        timezone: now.timeZoneName,
        device: 'معاينة (متصفح)',
        androidVersion: '—',
        battery: 100,
        locale: 'ar',
      );
    }
    try {
      final raw = await _ch.invokeMethod<String>('getDeviceContext');
      if (raw == null) return DeviceContext.now();
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final epoch = (j['epoch_ms'] as num?)?.toInt();
      return DeviceContext(
        datetime: epoch != null
            ? DateTime.fromMillisecondsSinceEpoch(epoch)
            : now,
        weekday: j['weekday']?.toString() ?? _arabicWeekday(now.weekday),
        timezone: j['timezone']?.toString() ?? now.timeZoneName,
        device: j['device']?.toString() ?? 'Android',
        androidVersion: j['android']?.toString() ?? '—',
        battery: (j['battery'] as num?)?.toInt() ?? -1,
        locale: j['locale']?.toString() ?? 'ar',
      );
    } catch (_) {
      return DeviceContext.now();
    }
  }

  static String _arabicWeekday(int wd) {
    const days = [
      'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس',
      'الجمعة', 'السبت', 'الأحد'
    ];
    return days[(wd - 1).clamp(0, 6)];
  }

  // -------------------------------------------------------- perception
  /// Returns (appName, screenElements, textDescription).
  Future<ScreenSnapshot> captureScreen() async {
    if (!isNativeAvailable) {
      return ScreenSnapshot(
        app: _sim.currentApp,
        elements: _sim.screen,
        description: _sim.describeScreen(),
      );
    }
    try {
      final raw = await _ch.invokeMethod<String>('captureScreen');
      if (raw == null) return _empty();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final app = json['app']?.toString() ?? 'unknown';
      final list = (json['elements'] as List? ?? []);
      final els = list.map((e) {
        final m = e as Map<String, dynamic>;
        return ScreenElement(
          type: m['type']?.toString() ?? 'View',
          text: m['text']?.toString() ?? '',
          clickable: m['clickable'] == true,
          editable: m['editable'] == true,
          scrollable: m['scrollable'] == true,
          id: (m['id']?.toString().isNotEmpty ?? false)
              ? m['id'].toString()
              : null,
        );
      }).toList();
      return ScreenSnapshot(
        app: app,
        elements: els,
        description: _describe(app, els),
      );
    } catch (e) {
      return ScreenSnapshot(
          app: 'error', elements: const [], description: 'خطأ في قراءة الشاشة: $e');
    }
  }

  ScreenSnapshot _empty() =>
      const ScreenSnapshot(app: 'unknown', elements: [], description: 'شاشة فارغة');

  String _describe(String app, List<ScreenElement> els) {
    final b = StringBuffer();
    b.writeln('التطبيق الحالي: $app');
    b.writeln('عناصر الشاشة:');
    for (final e in els.take(60)) {
      b.write('- ${e.type}');
      if (e.text.isNotEmpty) b.write(" '${e.text}'");
      if (e.id != null) b.write(' (id=${e.id})');
      if (e.clickable) b.write(' [قابل للنقر]');
      if (e.editable) b.write(' [حقل إدخال]');
      if (e.scrollable) b.write(' [قابل للتمرير]');
      b.writeln();
    }
    return b.toString();
  }

  // -------------------------------------------------------- execution
  /// Executes a tool and returns a human-readable result string.
  Future<String> execute(String tool, String? param) async {
    if (!isNativeAvailable) {
      return _sim.apply(tool, param);
    }
    try {
      // run_shell returns the REAL command output (string), not a bool.
      if (tool == 'run_shell') {
        final out = await _ch
            .invokeMethod<String>('run_shell', {'param': param ?? ''});
        return out == null || out.isEmpty
            ? 'نُفّذ الأمر (بدون مخرجات)'
            : 'مخرجات الأمر:\n$out';
      }
      final ok = await _ch.invokeMethod<bool>(tool, {'param': param}) ?? false;
      final label = param != null ? '$tool("$param")' : '$tool()';
      return ok ? 'تم تنفيذ $label بنجاح' : 'فشل تنفيذ $label على الشاشة';
    } on MissingPluginException {
      return _sim.apply(tool, param);
    } catch (e) {
      return 'خطأ أثناء تنفيذ $tool: $e';
    }
  }

  /// Direct shell execution for the in-app terminal screen. Returns the real
  /// output text. Falls back to a simulated response on web/preview.
  Future<String> runShell(String command, {int timeout = 20}) async {
    if (!isNativeAvailable) {
      return _sim.simulateShell(command);
    }
    try {
      final out = await _ch.invokeMethod<String>(
          'run_shell', {'param': command, 'timeout': timeout});
      return out ?? '(بدون مخرجات)';
    } catch (e) {
      return 'خطأ: $e';
    }
  }

  void resetSim() => _sim.reset();
}

class ScreenSnapshot {
  final String app;
  final List<ScreenElement> elements;
  final String description;
  const ScreenSnapshot(
      {required this.app, required this.elements, required this.description});
}

/// Real, accurate device context injected into every reasoning step.
class DeviceContext {
  final DateTime datetime;
  final String weekday;
  final String timezone;
  final String device;
  final String androidVersion;
  final int battery;
  final String locale;

  const DeviceContext({
    required this.datetime,
    required this.weekday,
    required this.timezone,
    required this.device,
    required this.androidVersion,
    required this.battery,
    required this.locale,
  });

  factory DeviceContext.now() {
    final n = DateTime.now();
    return DeviceContext(
      datetime: n,
      weekday: DeviceController._arabicWeekday(n.weekday),
      timezone: n.timeZoneName,
      device: 'Android',
      androidVersion: '—',
      battery: -1,
      locale: 'ar',
    );
  }

  String get hhmm =>
      '${datetime.hour.toString().padLeft(2, '0')}:${datetime.minute.toString().padLeft(2, '0')}';

  String get dateStr =>
      '${datetime.year}-${datetime.month.toString().padLeft(2, '0')}-${datetime.day.toString().padLeft(2, '0')}';

  /// A concise line the model reads every step so it NEVER guesses the time.
  String describe() {
    final b = StringBuffer();
    b.writeln('الوقت الحالي الآن بالضبط: $hhmm ($weekday $dateStr)');
    b.writeln('المنطقة الزمنية: $timezone');
    b.writeln('الجهاز: $device · أندرويد $androidVersion');
    if (battery >= 0) b.writeln('البطارية: $battery%');
    return b.toString().trim();
  }
}
