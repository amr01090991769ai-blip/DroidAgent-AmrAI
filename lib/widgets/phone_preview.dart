import 'package:flutter/material.dart';
import '../models/agent_models.dart';
import '../theme/app_theme.dart';

/// A stylised phone frame that renders the current (simulated) screen tree,
/// giving the user a visual of what the agent "sees" and controls.
class PhonePreview extends StatelessWidget {
  final List<ScreenElement> screen;
  final bool active;
  final String statusLine;

  const PhonePreview({
    super.key,
    required this.screen,
    required this.active,
    required this.statusLine,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF05070B),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
            color: active ? AppColors.accent : AppColors.border,
            width: active ? 2 : 1.5),
        boxShadow: active
            ? [
                BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.25),
                    blurRadius: 24,
                    spreadRadius: 2)
              ]
            : null,
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          // status bar / notch
          Container(
            height: 26,
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 60,
                  height: 6,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(20),
              ),
              padding: const EdgeInsets.all(12),
              child: screen.isEmpty
                  ? _emptyState()
                  : ListView.separated(
                      itemCount: screen.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, i) => _elementTile(screen[i]),
                    ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
            child: Row(
              children: [
                Icon(
                  active ? Icons.remove_red_eye_rounded : Icons.pause_rounded,
                  size: 13,
                  color: active ? AppColors.accent : AppColors.textFaint,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    statusLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.mono(
                        size: 10.5,
                        color: active
                            ? AppColors.accent
                            : AppColors.textFaint),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.smartphone_rounded,
              size: 40, color: AppColors.textFaint.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text('لا توجد جلسة نشطة',
              style: AppTheme.mono(size: 11, color: AppColors.textFaint)),
        ],
      ),
    );
  }

  Widget _elementTile(ScreenElement e) {
    Color badgeColor = AppColors.textFaint;
    if (e.editable) badgeColor = AppColors.secondary;
    if (e.clickable) badgeColor = AppColors.accent;
    if (e.scrollable) badgeColor = AppColors.warn;

    IconData icon = Icons.crop_square_rounded;
    if (e.type == 'Icon' || e.type == 'App') icon = Icons.apps_rounded;
    if (e.editable) icon = Icons.edit_rounded;
    if (e.clickable) icon = Icons.touch_app_rounded;
    if (e.type == 'Button') icon = Icons.smart_button_rounded;
    if (e.type == 'Toast' || e.type == 'Message') {
      icon = Icons.notifications_active_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: badgeColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: badgeColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.text.isEmpty ? e.type : e.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600),
                ),
                Text(
                  e.type + (e.id != null ? '  ·  ${e.id}' : ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.mono(size: 9, color: AppColors.textFaint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
