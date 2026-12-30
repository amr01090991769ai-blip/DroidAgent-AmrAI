import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../agent/agent_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// In-app terminal powered by the built-in native shell engine (no external
/// Termux needed). Lets the user run real system commands and see genuine
/// output — proving the terminal control channel works. Built by Omar AI team.
class TerminalScreen extends StatefulWidget {
  const TerminalScreen({super.key});

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_Line> _lines = [];
  bool _busy = false;

  static const List<String> _quick = [
    'getprop ro.product.model',
    'getprop ro.build.version.release',
    'dumpsys battery | grep level',
    'date',
    'pm list packages -3',
    'settings get system screen_brightness',
    'ls /sdcard',
    'echo مرحباً من فريق Omar AI',
  ];

  @override
  void initState() {
    super.initState();
    _lines.add(_Line(
      'DroidAgent Terminal · محرّك مدمج (بدون Termux خارجي)\n'
      'اكتب أمر نظام واضغط تنفيذ — ستظهر المخرجات الحقيقية.',
      _LineKind.system,
    ));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run([String? preset]) async {
    final cmd = (preset ?? _input.text).trim();
    if (cmd.isEmpty || _busy) return;
    final agent = context.read<AgentController>();
    setState(() {
      _lines.add(_Line('\$ $cmd', _LineKind.cmd));
      _busy = true;
      _input.clear();
    });
    _scrollToEnd();
    final out = await agent.device.runShell(cmd);
    if (!mounted) return;
    setState(() {
      _lines.add(_Line(out, _LineKind.output));
      _busy = false;
    });
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final agent = context.watch<AgentController>();
    final native = agent.nativeMode;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'الطرفية المدمجة',
              icon: Icons.terminal_rounded,
              trailing: StatusChip(
                label: native ? 'محرّك حقيقي' : 'وضع المعاينة',
                color: native ? AppColors.success : AppColors.warn,
                icon: native ? Icons.memory_rounded : Icons.visibility_rounded,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'محرّك نظام أصلي داخل التطبيق — يقرأ المخرجات الحقيقية ويستخدمه الوكيل كقناة تحكّم أسرع وأدق.',
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            // quick commands
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _quick.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ActionChip(
                  label: Text(_quick[i],
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.accent)),
                  backgroundColor: AppColors.surfaceAlt,
                  side: BorderSide(
                      color: AppColors.accent.withValues(alpha: 0.3)),
                  onPressed: _busy ? null : () => _run(_quick[i]),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // output console
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF05080D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: ListView.builder(
                  controller: _scroll,
                  itemCount: _lines.length + (_busy ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i >= _lines.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.accent),
                          ),
                          SizedBox(width: 8),
                          Text('جارٍ التنفيذ...',
                              style: TextStyle(
                                  color: AppColors.textFaint,
                                  fontSize: 12,
                                  fontFamily: 'monospace')),
                        ]),
                      );
                    }
                    final l = _lines[i];
                    return Directionality(
                      textDirection: TextDirection.ltr,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: SelectableText(
                          l.text,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            height: 1.4,
                            color: switch (l.kind) {
                              _LineKind.cmd => AppColors.accent,
                              _LineKind.system => AppColors.secondary,
                              _LineKind.output => AppColors.textPrimary,
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            // input row
            Row(
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _input,
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 13),
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => _run(),
                      decoration: InputDecoration(
                        hintText: '\$ اكتب أمراً…',
                        prefixIcon: const Icon(Icons.chevron_right_rounded,
                            color: AppColors.accent),
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _busy ? null : () => _run(),
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.play_arrow_rounded,
                          color: Color(0xFF05080D)),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'مسح',
                  onPressed: () => setState(() {
                    _lines
                      ..clear()
                      ..add(_Line('تم مسح الطرفية.', _LineKind.system));
                  }),
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.textFaint),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _LineKind { cmd, output, system }

class _Line {
  final String text;
  final _LineKind kind;
  _Line(this.text, this.kind);
}
