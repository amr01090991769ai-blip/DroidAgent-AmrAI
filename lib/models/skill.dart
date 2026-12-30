import 'package:flutter/material.dart';

/// A reusable, self-contained capability the agent can execute autonomously.
///
/// A skill is essentially a saved goal + expert instructions. When run, the
/// agent loads the skill's `prompt` as extra guidance and executes it end-to-end
/// with no user intervention — perfect for complex flows in big apps
/// (WhatsApp, banking, booking, etc.).
class Skill {
  final String id;
  String name;
  String description;
  IconData icon;
  String prompt; // the expert instruction / goal the agent will follow
  String category; // e.g. تواصل / إنتاجية / تسوّق / نظام
  bool builtIn;

  Skill({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.prompt,
    this.category = 'عام',
    this.builtIn = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'icon': icon.codePoint,
        'prompt': prompt,
        'category': category,
        'builtIn': builtIn,
      };

  factory Skill.fromJson(Map<String, dynamic> j) => Skill(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        description: j['description'] as String? ?? '',
        icon: IconData((j['icon'] as num?)?.toInt() ?? Icons.bolt_rounded.codePoint,
            fontFamily: 'MaterialIcons'),
        prompt: j['prompt'] as String? ?? '',
        category: j['category'] as String? ?? 'عام',
        builtIn: j['builtIn'] == true,
      );
}

/// Built-in starter skills shipped with the app.
class BuiltInSkills {
  static List<Skill> all() => [
        Skill(
          id: 'builtin_alarm',
          name: 'ضبط منبّه نسبي دقيق',
          description: 'اضبط منبّهاً بعد مدة من الآن (يحسب الوقت الحقيقي بدقة)',
          icon: Icons.alarm_add_rounded,
          category: 'نظام',
          builtIn: true,
          prompt:
              'اقرأ الوقت الحقيقي الحالي أولاً عبر get_datetime، ثم احسب الوقت المطلوب بدقة '
              'بإضافة المدة المطلوبة، ثم استخدم set_alarm بصيغة HH:mm|الرسالة. تحقق من صحة الحساب قبل الضبط.',
        ),
        Skill(
          id: 'builtin_whatsapp',
          name: 'إرسال رسالة واتساب',
          description: 'افتح واتساب وأرسل رسالة لجهة اتصال محددة',
          icon: Icons.chat_rounded,
          category: 'تواصل',
          builtIn: true,
          prompt:
              'افتح واتساب (com.whatsapp)، ابحث عن جهة الاتصال المطلوبة، افتح المحادثة، '
              'اكتب الرسالة في حقل الإدخال، ثم اضغط زر الإرسال. تأكد من ظهور الرسالة مرسلة.',
        ),
        Skill(
          id: 'builtin_search',
          name: 'بحث سريع في الويب',
          description: 'افتح المتصفح وابحث عن موضوع وأعِد الملخّص',
          icon: Icons.travel_explore_rounded,
          category: 'إنتاجية',
          builtIn: true,
          prompt:
              'افتح المتصفح، اكتب استعلام البحث في شريط العنوان، نفّذ البحث، ثم اقرأ النتائج '
              'ولخّص أهم 3 نقاط للمستخدم في رسالة task_complete.',
        ),
        Skill(
          id: 'builtin_toggle_wifi',
          name: 'تبديل الواي فاي عبر الطرفية',
          description: 'شغّل/أطفئ الواي فاي بسرعة عبر المحرّك المدمج',
          icon: Icons.wifi_rounded,
          category: 'نظام',
          builtIn: true,
          prompt:
              'استخدم run_shell لتبديل حالة الواي فاي عبر أمر: "svc wifi enable" أو "svc wifi disable" '
              'حسب المطلوب. اقرأ المخرجات للتأكد. إن تعذّر لأسباب صلاحيات، افتح الإعدادات وبدّله عبر الشاشة.',
        ),
        Skill(
          id: 'builtin_device_report',
          name: 'تقرير حالة الجهاز',
          description: 'اجمع معلومات الجهاز (موديل/أندرويد/بطارية) عبر الطرفية',
          icon: Icons.fact_check_rounded,
          category: 'نظام',
          builtIn: true,
          prompt:
              'استخدم run_shell لجمع المعلومات: "getprop ro.product.model" و'
              '"getprop ro.build.version.release" و"dumpsys battery | grep level". '
              'اقرأ المخرجات الحقيقية ثم لخّصها للمستخدم في رسالة task_complete واضحة.',
        ),
        Skill(
          id: 'builtin_brightness',
          name: 'ضبط سطوع الشاشة',
          description: 'اقرأ واضبط سطوع الشاشة بدقة عبر الطرفية',
          icon: Icons.brightness_6_rounded,
          category: 'نظام',
          builtIn: true,
          prompt:
              'اقرأ السطوع الحالي عبر run_shell: "settings get system screen_brightness". '
              'ثم اضبط القيمة المطلوبة (0-255) عبر: "settings put system screen_brightness القيمة". '
              'تحقّق من النتيجة بقراءة القيمة مرة أخرى.',
        ),
      ];
}
