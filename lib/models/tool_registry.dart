import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'agent_models.dart';

/// The complete toolset the DroidAgent exposes to the AI model
/// (mirrors the Function-Calling schema documented in the guide).
class ToolRegistry {
  static List<AgentTool> defaults() => [
        AgentTool(
          name: 'click',
          description: 'النقر على عنصر يحمل النص أو الوصف المحدد',
          paramHint: 'النص الظاهر على الزر أو الرابط',
          icon: Icons.touch_app_rounded,
          color: AppColors.accent,
        ),
        AgentTool(
          name: 'click_id',
          description: 'النقر باستخدام resource-id لدقة أعلى',
          paramHint: 'مثل com.app:id/button_send',
          icon: Icons.ads_click_rounded,
          color: AppColors.accent,
        ),
        AgentTool(
          name: 'long_press',
          description: 'ضغط مطول لإظهار القوائم المنبثقة',
          paramHint: 'النص المستهدف',
          icon: Icons.pan_tool_rounded,
          color: AppColors.secondary,
        ),
        AgentTool(
          name: 'type',
          description: 'كتابة نص في حقل الإدخال النشط',
          paramHint: 'النص المراد كتابته',
          icon: Icons.keyboard_rounded,
          color: AppColors.secondary,
        ),
        AgentTool(
          name: 'swipe',
          description: 'سحب الشاشة (up/down/left/right)',
          paramHint: 'الاتجاه',
          icon: Icons.swipe_rounded,
          color: AppColors.warn,
        ),
        AgentTool(
          name: 'open_app',
          description: 'فتح تطبيق عبر package name',
          paramHint: 'مثل com.whatsapp',
          icon: Icons.apps_rounded,
          color: AppColors.success,
        ),
        AgentTool(
          name: 'set_alarm',
          description:
              'ضبط منبّه بوقت دقيق مباشرة بدون تصفّح الشاشة (الأدق للمنبّه)',
          paramHint: 'HH:mm أو HH:mm|الرسالة — مثال 06:05|صحيان',
          icon: Icons.alarm_add_rounded,
          color: AppColors.success,
        ),
        AgentTool(
          name: 'set_timer',
          description: 'ضبط مؤقّت بعدد ثوانٍ دقيق مباشرة',
          paramHint: 'عدد الثواني أو ثوانٍ|الرسالة — مثال 300|شاي',
          icon: Icons.timer_rounded,
          color: AppColors.success,
        ),
        AgentTool(
          name: 'run_shell',
          description:
              'تنفيذ أمر نظام عبر المحرّك المدمج ويقرأ المخرجات الحقيقية (أسرع وأدق وأوفر للتوكنز — بدون تطبيق خارجي)',
          paramHint:
              'أمر shell — مثال: getprop ro.product.model · dumpsys battery · pm list packages',
          icon: Icons.terminal_rounded,
          color: AppColors.secondary,
        ),
        AgentTool(
          name: 'get_datetime',
          description: 'قراءة الوقت والتاريخ الحقيقيين للجهاز الآن',
          paramHint: 'بدون معامل',
          icon: Icons.schedule_rounded,
          color: AppColors.accent,
        ),
        AgentTool(
          name: 'press_back',
          description: 'العودة للخلف',
          paramHint: 'بدون معامل',
          icon: Icons.arrow_back_rounded,
          color: AppColors.textSecondary,
        ),
        AgentTool(
          name: 'press_home',
          description: 'الذهاب للشاشة الرئيسية',
          paramHint: 'بدون معامل',
          icon: Icons.home_rounded,
          color: AppColors.textSecondary,
        ),
        AgentTool(
          name: 'wait',
          description: 'انتظار تحميل الشاشة',
          paramHint: 'عدد الثواني',
          icon: Icons.hourglass_bottom_rounded,
          color: AppColors.textSecondary,
        ),
        AgentTool(
          name: 'take_screenshot_and_analyze',
          description: 'التقاط صورة وتحليلها بالرؤية عند فشل قراءة الشجرة',
          paramHint: 'بدون معامل',
          icon: Icons.center_focus_strong_rounded,
          color: AppColors.danger,
        ),
        AgentTool(
          name: 'task_complete',
          description: 'إنهاء المهمة وإبلاغ المستخدم',
          paramHint: 'رسالة النتيجة',
          icon: Icons.check_circle_rounded,
          color: AppColors.success,
        ),
      ];
}

/// Ready-made tasks the user can trigger with one tap.
class DemoTasks {
  static const List<DemoTask> all = [
    DemoTask(
      title: 'ضبط منبّه بعد 5 دقائق',
      command: 'افتح تطبيق الساعة واضبط منبّهاً بعد 5 دقائق',
      icon: Icons.alarm_rounded,
      targetApp: 'com.android.deskclock',
    ),
    DemoTask(
      title: 'إرسال رسالة واتساب',
      command: 'افتح واتساب وأرسل رسالة "أنا في الطريق" لأحمد',
      icon: Icons.chat_rounded,
      targetApp: 'com.whatsapp',
    ),
    DemoTask(
      title: 'بحث في المتصفح',
      command: 'افتح المتصفح وابحث عن أفضل مطاعم قريبة مني',
      icon: Icons.search_rounded,
      targetApp: 'com.android.chrome',
    ),
    DemoTask(
      title: 'تفعيل الوضع الليلي',
      command: 'افتح الإعدادات وفعّل الوضع الليلي',
      icon: Icons.dark_mode_rounded,
      targetApp: 'com.android.settings',
    ),
  ];
}
