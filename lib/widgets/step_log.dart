import 'package:flutter/material.dart';
import '../models/agent_models.dart';
import '../theme/app_theme.dart';

class StepLogTile extends StatelessWidget {
  final AgentStep step;
  const StepLogTile({super.key, required this.step});

  Color get _color {
    switch (step.status) {
      case StepStatus.success:
        return AppColors.accent;
      case StepStatus.completed:
        return AppColors.success;
      case StepStatus.failed:
        return AppColors.danger;
      case StepStatus.thinking:
        return AppColors.secondary;
      case StepStatus.info:
        return AppColors.textSecondary;
      case StepStatus.acting:
        return AppColors.warn;
    }
  }

  IconData get _icon {
    switch (step.status) {
      case StepStatus.completed:
        return Icons.flag_rounded;
      case StepStatus.failed:
        return Icons.close_rounded;
      case StepStatus.info:
        return Icons.info_outline_rounded;
      default:
        return Icons.bolt_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // timeline column
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: _color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: _color.withValues(alpha: 0.5)),
                ),
                alignment: Alignment.center,
                child: Icon(_icon, size: 15, color: _color),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _toolBadge(),
                      const Spacer(),
                      Text(
                        _fmt(step.time),
                        style: AppTheme.mono(
                            size: 9.5, color: AppColors.textFaint),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Thought (ReAct)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.psychology_rounded,
                          size: 14, color: AppColors.secondary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          step.thought,
                          style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              color: AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  if (step.result != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.output_rounded,
                            size: 13, color: _color),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            step.result!,
                            style: TextStyle(
                                fontSize: 11.5,
                                color: _color,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolBadge() {
    if (step.tool == 'init' || step.tool == 'stop') {
      return Text('SYSTEM',
          style: AppTheme.mono(
              size: 10, color: AppColors.textFaint, weight: FontWeight.w700));
    }
    final label = step.param != null
        ? '${step.tool}(${step.param})'
        : '${step.tool}()';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: AppTheme.mono(
              size: 10.5, color: _color, weight: FontWeight.w700)),
    );
  }

  String _fmt(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
}
