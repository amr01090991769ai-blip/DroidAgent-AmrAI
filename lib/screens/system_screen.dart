import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../agent/agent_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// Permissions, architecture overview and floating-widget toggle.
class SystemScreen extends StatelessWidget {
  const SystemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final agent = context.watch<AgentController>();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('النظام والصلاحيات',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              ),
              IconButton(
                tooltip: 'إعادة فحص الأذونات',
                onPressed: () => agent.recheckPermissions(),
                icon: const Icon(Icons.refresh_rounded,
                    color: AppColors.accent),
              ),
            ],
          ),
          if (!agent.nativeMode)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warn.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.warn.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.desktop_windows_rounded,
                      size: 18, color: AppColors.warn),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        'وضع المعاينة (متصفح): التحكم الفعلي يعمل فقط على APK مثبّت على جهاز أندرويد.',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                            height: 1.5)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const SectionHeader(
              title: 'الصلاحيات المطلوبة',
              icon: Icons.security_rounded),
          const SizedBox(height: 12),
          _perm(
            'خدمة الوصول (Accessibility)',
            'تقرأ شجرة الواجهة وتنفّذ النقر والكتابة والسحب',
            Icons.accessibility_new_rounded,
            agent.accessibilityGranted,
            () => _toggle(agent, 'a11y'),
          ),
          _perm(
            'النافذة العائمة (Overlay)',
            'زر عائم فوق كل التطبيقات للتحكم السريع',
            Icons.picture_in_picture_alt_rounded,
            agent.overlayGranted,
            () => _toggle(agent, 'overlay'),
          ),
          _perm(
            'الميكروفون (RECORD_AUDIO)',
            'استقبال الأوامر الصوتية',
            Icons.mic_rounded,
            agent.micGranted,
            () => _toggle(agent, 'mic'),
          ),
          const SizedBox(height: 24),
          const SectionHeader(
              title: 'معمارية الوكيل',
              icon: Icons.account_tree_rounded),
          const SizedBox(height: 12),
          _layer('1 · طبقة الإدراك', 'AccessibilityService + سياق الجهاز الحقيقي',
              Icons.remove_red_eye_rounded, AppColors.accent),
          _layer('2 · العقل', 'محرّك ReAct متعدد المزوّدين + تدوير مفاتيح',
              Icons.psychology_rounded, AppColors.secondary),
          _layer('3 · التنفيذ', 'accessibility · intents دقيقة · Termux',
              Icons.bolt_rounded, AppColors.warn),
          _layer('4 · الواجهة', 'زر عائم + أوامر صوتية + مهارات',
              Icons.dashboard_customize_rounded, AppColors.success),
          const SizedBox(height: 24),
          const SectionHeader(
              title: 'قناة التحكّم عبر الطرفية المدمجة',
              icon: Icons.terminal_rounded),
          const SizedBox(height: 12),
          GlowPanel(
            borderColor: AppColors.secondary.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.memory_rounded,
                        color: AppColors.secondary, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text('محرّك نظام أصلي — بدون تطبيق خارجي',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                    'أصبح التحكّم بالطرفية مدمجاً في قلب التطبيق مباشرةً — لا حاجة لتثبيت Termux '
                    'ولا أي إعداد يدوي. يشغّل الوكيل أوامر النظام عبر أداة run_shell ويقرأ '
                    'المخرجات الحقيقية (stdout/stderr) فيتخذ قراره التالي بدقة، مع توفير استهلاك الذكاء الاصطناعي.',
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.6)),
                const SizedBox(height: 12),
                _termuxStep('✓', 'يعمل فوراً بمجرد تثبيت التطبيق — صفر إعدادات.'),
                _termuxStep('✓',
                    'جرّبه بنفسك من تبويب «الطرفية»: getprop · dumpsys · pm · settings.'),
                _termuxStep('✓',
                    'الوكيل يفضّل الأوامر النظامية عندما تكون أسرع وأدق من تصفّح الشاشة.'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          GlowPanel(
            borderColor: AppColors.accent.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.picture_in_picture_alt_rounded,
                        color: AppColors.accent, size: 20),
                    SizedBox(width: 10),
                    Text('نافذة الحالة العائمة',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                    'تظهر خارج التطبيق فوق كل الشاشات: فقاعة صغيرة قابلة للسحب تتوسّع إلى لوحة تعرض خطوة الوكيل الحالية وتفكيره مباشرةً، مع شريط تقدّم وزر إيقاف — فتشاهد الوكيل وهو يتحكم في الهاتف حتى بعد خروجك من التطبيق.',
                    style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.6)),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: agent.overlayGranted,
                  activeThumbColor: AppColors.accent,
                  title: const Text('صلاحية النافذة العائمة',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: const Text('اضغط لفتح إعدادات النظام ومنح الصلاحية',
                      style: TextStyle(fontSize: 10.5)),
                  onChanged: (_) => _toggle(agent, 'overlay'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: agent.overlayGranted
                            ? () => agent.startFloatingWidget()
                            : null,
                        icon: const Icon(Icons.play_arrow_rounded,
                            size: 16, color: AppColors.success),
                        label: const Text('تشغيل الفقاعة',
                            style: TextStyle(
                                color: AppColors.success, fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                            side: BorderSide(
                                color: AppColors.success
                                    .withValues(alpha: 0.4))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => agent.stopFloatingWidget(),
                        icon: const Icon(Icons.stop_rounded,
                            size: 16, color: AppColors.danger),
                        label: const Text('إيقاف',
                            style: TextStyle(
                                color: AppColors.danger, fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                            side: BorderSide(
                                color: AppColors.danger
                                    .withValues(alpha: 0.4))),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                Text('DroidAgent v1.1 · Flutter + Kotlin (Android)',
                    style:
                        AppTheme.mono(size: 10, color: AppColors.textFaint)),
                const SizedBox(height: 4),
                Text('تطوير فريق Omar AI',
                    style: AppTheme.mono(
                        size: 10, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _toggle(AgentController agent, String which) =>
      agent.togglePermission(which);

  Widget _termuxStep(String n, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.secondary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Text(n,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.secondary)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.5)),
          ),
        ],
      ),
    );
  }

  Widget _perm(String title, String sub, IconData icon, bool granted,
      VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: GlowPanel(
        padding: const EdgeInsets.all(14),
        borderColor: granted
            ? AppColors.success.withValues(alpha: 0.35)
            : AppColors.danger.withValues(alpha: 0.35),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (granted ? AppColors.success : AppColors.danger)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon,
                  size: 20,
                  color: granted ? AppColors.success : AppColors.danger),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          height: 1.4)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            granted
                ? const StatusChip(
                    label: 'ممنوحة',
                    color: AppColors.success,
                    icon: Icons.check_rounded)
                : GestureDetector(
                    onTap: onTap,
                    child: const StatusChip(
                        label: 'منح',
                        color: AppColors.danger,
                        icon: Icons.lock_open_rounded),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _layer(String title, String sub, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border(
            right: BorderSide(color: color, width: 3),
            top: BorderSide(color: AppColors.border),
            bottom: BorderSide(color: AppColors.border),
            left: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                Text(sub,
                    style: AppTheme.mono(
                        size: 10, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
