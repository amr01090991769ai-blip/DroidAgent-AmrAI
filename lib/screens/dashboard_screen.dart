import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../agent/agent_controller.dart';
import '../models/tool_registry.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/phone_preview.dart';
import '../widgets/step_log.dart';
import 'voice_sheet.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _run(AgentController agent, String cmd) {
    FocusScope.of(context).unfocus();
    agent.startTask(cmd);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final agent = context.watch<AgentController>();
    // auto scroll on new steps
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (agent.isRunning) _scrollToBottom();
    });

    return SafeArea(
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(agent),
            const SizedBox(height: 16),
            _brainStatus(agent),
            const SizedBox(height: 16),
            _commandBar(agent),
            const SizedBox(height: 16),
            if (agent.steps.isEmpty) _quickTasks(agent),
            const SizedBox(height: 8),
            _liveSection(agent),
            const SizedBox(height: 16),
            if (agent.steps.isNotEmpty) _logSection(agent),
          ],
        ),
      ),
    );
  }

  Widget _header(AgentController agent) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
            color: AppColors.accent.withValues(alpha: 0.08),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/icons/app_icon.png',
                width: 34, height: 34, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('DroidAgent',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5)),
            Text('وكيل أندرويد مستقل · من فريق Omar AI',
                style: AppTheme.mono(
                    size: 10.5, color: AppColors.textSecondary)),
          ],
        ),
        const Spacer(),
        _stateBadge(agent.state),
      ],
    );
  }

  Widget _stateBadge(AgentState s) {
    switch (s) {
      case AgentState.running:
        return const Row(children: [
          PulseDot(color: AppColors.accent),
          SizedBox(width: 6),
          StatusChip(label: 'يعمل', color: AppColors.accent),
        ]);
      case AgentState.paused:
        return const StatusChip(
            label: 'متوقف', color: AppColors.warn, icon: Icons.pause_rounded);
      case AgentState.completed:
        return const StatusChip(
            label: 'اكتمل',
            color: AppColors.success,
            icon: Icons.check_rounded);
      case AgentState.failed:
        return const StatusChip(
            label: 'فشل', color: AppColors.danger, icon: Icons.close_rounded);
      case AgentState.idle:
        return const StatusChip(
            label: 'جاهز',
            color: AppColors.textSecondary,
            icon: Icons.circle_outlined);
    }
  }

  Widget _brainStatus(AgentController agent) {
    return GlowPanel(
      glow: agent.isRunning,
      borderColor: agent.isRunning ? AppColors.accent : AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_rounded,
                  size: 18,
                  color: agent.isRunning
                      ? AppColors.secondary
                      : AppColors.textSecondary),
              const SizedBox(width: 8),
              const Text('عقل الوكيل',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14)),
              const Spacer(),
              Flexible(
                child: Text(
                  agent.modelStore.active?.name ?? 'لا يوجد نموذج',
                  textAlign: TextAlign.left,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.mono(
                      size: 10,
                      color: agent.hasActiveModel
                          ? AppColors.accent
                          : AppColors.textFaint),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                  agent.nativeMode
                      ? Icons.smartphone_rounded
                      : Icons.desktop_windows_rounded,
                  size: 12,
                  color: AppColors.textFaint),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  agent.nativeMode
                      ? 'وضع الجهاز الحقيقي — تحكم كامل'
                      : 'وضع المعاينة — بيئة أندرويد افتراضية',
                  style: AppTheme.mono(size: 9, color: AppColors.textFaint),
                ),
              ),
              if (agent.deviceContextInfo != null) ...[
                const Icon(Icons.schedule_rounded,
                    size: 11, color: AppColors.accent),
                const SizedBox(width: 4),
                Text(agent.deviceContextInfo!.hhmm,
                    style:
                        AppTheme.mono(size: 9.5, color: AppColors.accent)),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            agent.currentThought.isEmpty
                ? agent.statusMessage
                : agent.currentThought,
            style: const TextStyle(
                fontSize: 13, height: 1.6, color: AppColors.textPrimary),
          ),
          if (agent.currentGoal.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.flag_rounded,
                      size: 14, color: AppColors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('الهدف: ${agent.currentGoal}',
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _commandBar(AgentController agent) {
    final running = agent.isRunning;
    return Column(
      children: [
        GlowPanel(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  enabled: !running,
                  style: const TextStyle(fontSize: 13.5),
                  onSubmitted: (v) => _run(agent, v),
                  decoration: const InputDecoration(
                    hintText: 'اكتب أمراً... مثل: افتح الساعة واضبط منبّهاً',
                    hintStyle: TextStyle(
                        color: AppColors.textFaint, fontSize: 12.5),
                    border: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              IconButton(
                onPressed: running
                    ? null
                    : () => showModalBottomSheet(
                          context: context,
                          backgroundColor: Colors.transparent,
                          isScrollControlled: true,
                          builder: (_) => VoiceSheet(
                            onResult: (t) {
                              _controller.text = t;
                              _run(agent, t);
                            },
                          ),
                        ),
                icon: const Icon(Icons.mic_rounded,
                    color: AppColors.secondary),
                tooltip: 'أمر صوتي',
              ),
              Container(
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppColors.accentDim, AppColors.accent]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  onPressed: running
                      ? null
                      : () => _run(agent, _controller.text),
                  icon: const Icon(Icons.send_rounded,
                      color: Color(0xFF04120F)),
                  tooltip: 'تشغيل الوكيل',
                ),
              ),
            ],
          ),
        ),
        if (agent.isBusy || agent.state == AgentState.completed ||
            agent.state == AgentState.failed) ...[
          const SizedBox(height: 10),
          _controlButtons(agent),
        ],
      ],
    );
  }

  Widget _controlButtons(AgentController agent) {
    return Row(
      children: [
        if (agent.state == AgentState.running)
          Expanded(
            child: _ctrlBtn('إيقاف مؤقت', Icons.pause_rounded,
                AppColors.warn, agent.pause),
          ),
        if (agent.state == AgentState.paused)
          Expanded(
            child: _ctrlBtn('استئناف', Icons.play_arrow_rounded,
                AppColors.success, agent.resume),
          ),
        if (agent.isBusy) ...[
          const SizedBox(width: 10),
          Expanded(
            child: _ctrlBtn(
                'إيقاف', Icons.stop_rounded, AppColors.danger, agent.stop),
          ),
        ],
        if (agent.state == AgentState.completed ||
            agent.state == AgentState.failed)
          Expanded(
            child: _ctrlBtn('مهمة جديدة', Icons.refresh_rounded,
                AppColors.accent, () {
              _controller.clear();
              agent.reset(keepGoal: false);
            }),
          ),
      ],
    );
  }

  Widget _ctrlBtn(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18, color: color),
      label: Text(label,
          style: TextStyle(color: color, fontWeight: FontWeight.w700)),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: color.withValues(alpha: 0.5)),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _quickTasks(AgentController agent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
            title: 'مهام جاهزة', icon: Icons.rocket_launch_rounded),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 2.4,
          children: DemoTasks.all.map((t) {
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _run(agent, t.command),
              child: GlowPanel(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(t.icon,
                          size: 18, color: AppColors.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(t.title,
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              height: 1.3)),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _liveSection(AgentController agent) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: AspectRatio(
            aspectRatio: 0.58,
            child: PhonePreview(
              screen: agent.currentScreen,
              active: agent.isRunning,
              statusLine: agent.isRunning
                  ? 'قراءة شجرة الواجهة...'
                  : (agent.currentGoal.isEmpty ? 'خامل' : 'متوقف'),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 4,
          child: Column(
            children: [
              _miniStat('${agent.steps.length}', 'خطوة',
                  Icons.format_list_numbered_rounded, AppColors.accent),
              const SizedBox(height: 10),
              _miniStat('${agent.enabledToolsCount}', 'أداة مفعّلة',
                  Icons.build_rounded, AppColors.secondary),
              const SizedBox(height: 10),
              _permStat(agent),
            ],
          ),
        ),
      ],
    );
  }

  Widget _miniStat(String value, String label, IconData icon, Color color) {
    return GlowPanel(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: color)),
              Text(label,
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _permStat(AgentController agent) {
    final all = agent.accessibilityGranted &&
        agent.overlayGranted &&
        agent.micGranted;
    return GlowPanel(
      padding: const EdgeInsets.all(12),
      borderColor: all
          ? AppColors.success.withValues(alpha: 0.4)
          : AppColors.warn.withValues(alpha: 0.4),
      child: Row(
        children: [
          Icon(all ? Icons.verified_user_rounded : Icons.gpp_maybe_rounded,
              size: 20,
              color: all ? AppColors.success : AppColors.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(all ? 'الصلاحيات مفعّلة' : 'صلاحيات ناقصة',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: all ? AppColors.success : AppColors.warn)),
                Text('Accessibility · Overlay · Mic',
                    style: AppTheme.mono(
                        size: 8.5, color: AppColors.textFaint)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _logSection(AgentController agent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'سجل التنفيذ',
          icon: Icons.terminal_rounded,
          trailing: Text('${agent.steps.length} إجراء',
              style: AppTheme.mono(
                  size: 10.5, color: AppColors.textSecondary)),
        ),
        const SizedBox(height: 14),
        ...agent.steps.map((s) => StepLogTile(step: s)),
      ],
    );
  }
}
