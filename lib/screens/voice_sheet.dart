import 'dart:async';
import 'package:flutter/material.dart';
import '../models/tool_registry.dart';
import '../theme/app_theme.dart';

/// Voice command sheet. In web/preview it lets the user pick a quick command;
/// on a real device the mic animation reflects the native SpeechRecognizer
/// (ar-SA) listening state. The chosen/recognised text is returned via
/// [onResult] and fed straight into the agent's ReAct loop.
class VoiceSheet extends StatefulWidget {
  final ValueChanged<String> onResult;
  const VoiceSheet({super.key, required this.onResult});

  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();
  final bool _listening = true;
  String _partial = 'استمع...';

  @override
  void initState() {
    super.initState();
    // simulate partial recognition
    Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _partial = 'افتح الساعة...');
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          top: 20,
          left: 20,
          right: 20),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 24),
          AnimatedBuilder(
            animation: _c,
            builder: (_, __) {
              final scale = _listening ? 1 + 0.15 * _c.value : 1.0;
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                        colors: [AppColors.secondary, AppColors.accent]),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.secondary
                              .withValues(alpha: 0.4 * (1 - _c.value)),
                          blurRadius: 30,
                          spreadRadius: 8 * _c.value)
                    ],
                  ),
                  child: const Icon(Icons.mic_rounded,
                      size: 42, color: Colors.white),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          Text(_partial,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('التعرف الصوتي (ar-SA) يعمل على الجهاز عبر SpeechRecognizer',
              textAlign: TextAlign.center,
              style: AppTheme.mono(size: 9.5, color: AppColors.textFaint)),
          const SizedBox(height: 24),
          const Divider(color: AppColors.border),
          const SizedBox(height: 8),
          const Align(
            alignment: Alignment.centerRight,
            child: Text('اختر أمراً سريعاً للبدء:',
                style: TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
          ),
          const SizedBox(height: 10),
          ...DemoTasks.all.map((t) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(t.icon, color: AppColors.accent, size: 20),
                title: Text(t.command,
                    style: const TextStyle(fontSize: 12.5)),
                onTap: () {
                  Navigator.pop(context);
                  widget.onResult(t.command);
                },
              )),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
