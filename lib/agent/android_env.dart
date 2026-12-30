import '../models/agent_models.dart';

/// A lightweight virtual Android environment used inside the preview so the
/// REAL model's tool calls (click/type/open_app...) actually change a visible
/// screen state. On-device this class is replaced by AccessibilityService,
/// but the model reasoning + tool protocol is IDENTICAL.
class AndroidEnv {
  String currentApp = 'launcher';
  final List<String> _typed = [];

  List<ScreenElement> screen = const [
    ScreenElement(type: 'Launcher', text: 'الشاشة الرئيسية'),
    ScreenElement(type: 'Icon', text: 'الساعة', clickable: true, id: 'app/clock'),
    ScreenElement(type: 'Icon', text: 'واتساب', clickable: true, id: 'app/whatsapp'),
    ScreenElement(type: 'Icon', text: 'المتصفح', clickable: true, id: 'app/chrome'),
    ScreenElement(type: 'Icon', text: 'الإعدادات', clickable: true, id: 'app/settings'),
    ScreenElement(type: 'Icon', text: 'الرسائل', clickable: true, id: 'app/sms'),
  ];

  String describeScreen() {
    final b = StringBuffer();
    b.writeln('التطبيق الحالي: $currentApp');
    b.writeln('عناصر الشاشة:');
    for (final e in screen) {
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

  /// Applies a tool action and returns a human-readable result string.
  String apply(String tool, String? param) {
    switch (tool) {
      case 'open_app':
        return _openApp(param ?? '');
      case 'click':
      case 'click_id':
        return _click(param ?? '');
      case 'type':
        _typed.add(param ?? '');
        screen = [
          ...screen.where((e) => !e.editable),
          ScreenElement(type: 'Field', text: param ?? '', editable: true),
          const ScreenElement(type: 'Button', text: 'إرسال', clickable: true),
          const ScreenElement(type: 'Button', text: 'حفظ', clickable: true),
        ];
        return 'تمت كتابة: "${param ?? ''}"';
      case 'set_alarm':
        final parts = (param ?? '').split('|');
        final time = parts.isNotEmpty ? parts[0] : '';
        final label = parts.length > 1 ? parts[1] : 'DroidAgent';
        currentApp = 'com.android.deskclock';
        screen = [
          const ScreenElement(type: 'App', text: 'الساعة'),
          ScreenElement(type: 'Alarm', text: 'منبّه $time — $label [مفعّل]'),
          const ScreenElement(type: 'Toast', text: 'تم ضبط المنبّه ✓'),
        ];
        return 'تم ضبط منبّه دقيق على الساعة $time ($label)';
      case 'set_timer':
        final parts = (param ?? '').split('|');
        final secs = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
        return 'تم ضبط مؤقّت دقيق لمدة $secs ثانية';
      case 'run_shell':
        return 'مخرجات الأمر:\n${simulateShell(param ?? '')}';
      case 'get_datetime':
        final n = DateTime.now();
        return 'الوقت الآن ${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
      case 'swipe':
        return 'تم السحب باتجاه ${param ?? 'up'}';
      case 'long_press':
        return 'ضغط مطول على "${param ?? ''}"، ظهرت قائمة سياقية';
      case 'press_back':
        return 'تم الرجوع للخلف';
      case 'press_home':
        currentApp = 'launcher';
        return 'تم الرجوع للشاشة الرئيسية';
      case 'wait':
        return 'تم الانتظار ${param ?? '1'} ثانية';
      case 'take_screenshot_and_analyze':
        return 'تم التقاط الشاشة وتحليلها بصرياً';
      default:
        return 'إجراء غير معروف: $tool';
    }
  }

  /// Simulates the built-in native shell for web/preview so the terminal
  /// screen and run_shell tool remain testable without a device.
  String simulateShell(String cmd) {
    final c = cmd.trim();
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    if (c.isEmpty) return 'exit_code=0';
    if (c.startsWith('echo ')) {
      return 'exit_code=0\nstdout:\n${c.substring(5)}';
    }
    if (c == 'date' || c.startsWith('date ')) {
      return 'exit_code=0\nstdout:\n${now.year}-${two(now.month)}-${two(now.day)} '
          '${two(now.hour)}:${two(now.minute)}:${two(now.second)}';
    }
    if (c.contains('getprop ro.product.model')) {
      return 'exit_code=0\nstdout:\nPreview Device';
    }
    if (c.contains('getprop ro.build.version.release')) {
      return 'exit_code=0\nstdout:\n14';
    }
    if (c.startsWith('pm list packages')) {
      return 'exit_code=0\nstdout:\npackage:com.android.settings\n'
          'package:com.android.chrome\npackage:com.whatsapp\n'
          'package:com.android.deskclock';
    }
    if (c.startsWith('ls')) {
      return 'exit_code=0\nstdout:\nAndroid  DCIM  Download  Pictures';
    }
    if (c.contains('dumpsys battery')) {
      return 'exit_code=0\nstdout:\n  level: 100\n  status: 2 (charging)';
    }
    if (c.startsWith('settings ') || c.startsWith('svc ') || c.startsWith('am ') ||
        c.startsWith('input ')) {
      return 'exit_code=0\n(نُفّذ الأمر في المعاينة)';
    }
    return 'exit_code=0\nstdout:\n(محاكاة) نُفّذ: $c';
  }

  String _openApp(String pkg) {
    final p = pkg.toLowerCase();
    if (p.contains('clock') || p.contains('ساعة') || p.contains('deskclock')) {
      currentApp = 'com.android.deskclock';
      screen = const [
        ScreenElement(type: 'App', text: 'الساعة'),
        ScreenElement(type: 'Tab', text: 'المنبّه', clickable: true),
        ScreenElement(type: 'Tab', text: 'مؤقّت', clickable: true),
        ScreenElement(type: 'Button', text: 'إضافة منبّه', clickable: true, id: 'fab_add'),
      ];
      return 'تم فتح تطبيق الساعة';
    }
    if (p.contains('whatsapp') || p.contains('واتساب')) {
      currentApp = 'com.whatsapp';
      screen = const [
        ScreenElement(type: 'Screen', text: 'المحادثات'),
        ScreenElement(type: 'Field', text: 'بحث', editable: true, id: 'search'),
        ScreenElement(type: 'Contact', text: 'أحمد', clickable: true),
        ScreenElement(type: 'Contact', text: 'محمد', clickable: true),
      ];
      return 'تم فتح واتساب';
    }
    if (p.contains('chrome') || p.contains('متصفح') || p.contains('browser')) {
      currentApp = 'com.android.chrome';
      screen = const [
        ScreenElement(type: 'Field', text: 'ابحث أو اكتب رابطاً', editable: true, id: 'url'),
        ScreenElement(type: 'Button', text: 'بحث', clickable: true),
      ];
      return 'تم فتح المتصفح';
    }
    if (p.contains('settings') || p.contains('إعدادات')) {
      currentApp = 'com.android.settings';
      screen = const [
        ScreenElement(type: 'List', text: 'العرض', clickable: true, scrollable: true),
        ScreenElement(type: 'List', text: 'الشبكة', clickable: true),
        ScreenElement(type: 'List', text: 'البطارية', clickable: true),
      ];
      return 'تم فتح الإعدادات';
    }
    currentApp = pkg;
    screen = const [
      ScreenElement(type: 'Screen', text: 'الواجهة الرئيسية', scrollable: true),
      ScreenElement(type: 'Button', text: 'موافق', clickable: true),
    ];
    return 'تم فتح التطبيق: $pkg';
  }

  String _click(String target) {
    final t = target.toLowerCase();
    if (t.contains('منبّه') || t.contains('منبه') || t.contains('إضافة')) {
      screen = const [
        ScreenElement(type: 'TimePicker', text: 'اختر الوقت', editable: true),
        ScreenElement(type: 'Field', text: '', editable: true, id: 'time'),
        ScreenElement(type: 'Button', text: 'حفظ', clickable: true),
      ];
      return 'تم النقر على "$target" — ظهرت لوحة الوقت';
    }
    if (t.contains('حفظ') || t.contains('إرسال') || t.contains('save')) {
      screen = [
        ScreenElement(type: 'Toast', text: 'تم بنجاح ✓'),
        ...screen.where((e) => e.type != 'Field'),
      ];
      return 'تم النقر على "$target" — تم الحفظ/الإرسال';
    }
    if (t.contains('بحث') || t.contains('search') || t.contains('رابط')) {
      screen = const [
        ScreenElement(type: 'Field', text: '', editable: true, id: 'input'),
      ];
      return 'تم النقر على "$target" — الحقل جاهز للكتابة';
    }
    if (t.contains('أحمد') || t.contains('محمد')) {
      screen = const [
        ScreenElement(type: 'Field', text: 'اكتب رسالة', editable: true, id: 'msg'),
      ];
      return 'تم فتح المحادثة مع "$target"';
    }
    if (t.contains('عرض')) {
      screen = const [
        ScreenElement(type: 'Switch', text: 'الوضع الليلي', clickable: true),
        ScreenElement(type: 'Switch', text: 'السطوع التلقائي', clickable: true),
      ];
      return 'تم فتح "$target"';
    }
    if (t.contains('ليلي') || t.contains('dark')) {
      screen = const [
        ScreenElement(type: 'Switch', text: 'الوضع الليلي [مفعّل]'),
        ScreenElement(type: 'Toast', text: 'تم التفعيل'),
      ];
      return 'تم تفعيل "$target"';
    }
    return 'تم النقر على "$target"';
  }

  void reset() {
    currentApp = 'launcher';
    _typed.clear();
    screen = const [
      ScreenElement(type: 'Launcher', text: 'الشاشة الرئيسية'),
      ScreenElement(type: 'Icon', text: 'الساعة', clickable: true, id: 'app/clock'),
      ScreenElement(type: 'Icon', text: 'واتساب', clickable: true, id: 'app/whatsapp'),
      ScreenElement(type: 'Icon', text: 'المتصفح', clickable: true, id: 'app/chrome'),
      ScreenElement(type: 'Icon', text: 'الإعدادات', clickable: true, id: 'app/settings'),
      ScreenElement(type: 'Icon', text: 'الرسائل', clickable: true, id: 'app/sms'),
    ];
  }
}
