import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../agent/agent_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final agent = context.watch<AgentController>();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const Text('صندوق الأدوات',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(
              'الإجراءات التي يستطيع الوكيل استدعاؤها عبر Function-Calling. عطّل أي أداة لمنع الوكيل من استخدامها.',
              style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.6)),
          const SizedBox(height: 20),
          GlowPanel(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: AppColors.accent, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      '${agent.enabledToolsCount} من ${agent.tools.length} أدوات مفعّلة',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...agent.tools.map((tool) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                child: GlowPanel(
                  padding: const EdgeInsets.all(14),
                  borderColor: tool.enabled
                      ? tool.color.withValues(alpha: 0.35)
                      : AppColors.border,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: tool.color.withValues(
                              alpha: tool.enabled ? 0.15 : 0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(tool.icon,
                            size: 20,
                            color: tool.enabled
                                ? tool.color
                                : AppColors.textFaint),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text('${tool.name}()',
                                      style: AppTheme.mono(
                                          size: 12.5,
                                          weight: FontWeight.w700,
                                          color: tool.enabled
                                              ? AppColors.textPrimary
                                              : AppColors.textFaint)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(tool.description,
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                    height: 1.4)),
                            const SizedBox(height: 3),
                            Text('param: ${tool.paramHint}',
                                style: AppTheme.mono(
                                    size: 9.5,
                                    color: AppColors.textFaint)),
                          ],
                        ),
                      ),
                      Switch(
                        value: tool.enabled,
                        activeThumbColor: tool.color,
                        onChanged: (_) => agent.toggleTool(tool),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
