import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../agent/agent_controller.dart';
import '../agent/skill_store.dart';
import '../models/skill.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// The Skills library — reusable capabilities the agent runs autonomously.
class SkillsScreen extends StatelessWidget {
  final void Function()? onRun; // switch to dashboard after launching
  const SkillsScreen({super.key, this.onRun});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SkillStore>();
    return SafeArea(
      child: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              const Text('المهارات',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(
                  'قدرات جاهزة ينفّذها الوكيل بالكامل وبشكل مستقل بدون تدخّل منك. أنشئ مهاراتك الخاصة لأي تطبيق.',
                  style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.6)),
              const SizedBox(height: 18),
              if (!store.isLoaded)
                const Center(child: CircularProgressIndicator())
              else
                ...store.skills.map((s) => _SkillCard(
                      skill: s,
                      onRun: () => _run(context, s),
                    )),
            ],
          ),
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: ElevatedButton.icon(
              onPressed: () => _openEditor(context, null),
              icon: const Icon(Icons.add_rounded, color: Color(0xFF04120F)),
              label: const Text('إنشاء مهارة جديدة',
                  style: TextStyle(
                      color: Color(0xFF04120F), fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _run(BuildContext context, Skill s) {
    final agent = context.read<AgentController>();
    if (!agent.hasActiveModel) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('أضف نموذجاً ومفتاح API أولاً من تبويب "النماذج"'),
          backgroundColor: AppColors.warn));
      return;
    }
    agent.runSkill(skillName: s.name, skillPrompt: s.prompt, userGoal: s.name);
    onRun?.call();
  }

  void _openEditor(BuildContext context, Skill? existing) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SkillEditorSheet(existing: existing),
    );
  }
}

class _SkillCard extends StatelessWidget {
  final Skill skill;
  final VoidCallback onRun;
  const _SkillCard({required this.skill, required this.onRun});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: GlowPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(skill.icon,
                      size: 22, color: AppColors.secondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(skill.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 8),
                          if (skill.builtIn)
                            const StatusChip(
                                label: 'مدمجة', color: AppColors.textSecondary),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(skill.category,
                          style: const TextStyle(
                              fontSize: 10.5, color: AppColors.secondary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(skill.description,
                style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.5)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onRun,
                    icon: const Icon(Icons.play_arrow_rounded,
                        size: 18, color: Color(0xFF04120F)),
                    label: const Text('تشغيل',
                        style: TextStyle(
                            color: Color(0xFF04120F),
                            fontWeight: FontWeight.w800,
                            fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    backgroundColor: Colors.transparent,
                    isScrollControlled: true,
                    builder: (_) => SkillEditorSheet(existing: skill),
                  ),
                  icon: const Icon(Icons.edit_rounded,
                      size: 18, color: AppColors.textSecondary),
                ),
                IconButton(
                  onPressed: () =>
                      context.read<SkillStore>().removeSkill(skill.id),
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: AppColors.danger),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet to create / edit a skill.
class SkillEditorSheet extends StatefulWidget {
  final Skill? existing;
  const SkillEditorSheet({super.key, this.existing});

  @override
  State<SkillEditorSheet> createState() => _SkillEditorSheetState();
}

class _SkillEditorSheetState extends State<SkillEditorSheet> {
  late TextEditingController _name;
  late TextEditingController _desc;
  late TextEditingController _prompt;
  late TextEditingController _category;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _prompt = TextEditingController(text: e?.prompt ?? '');
    _category = TextEditingController(text: e?.category ?? 'عام');
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _prompt.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = context.read<SkillStore>();
    if (_name.text.trim().isEmpty || _prompt.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('أدخل اسم المهارة وتعليماتها'),
          backgroundColor: AppColors.danger));
      return;
    }
    if (widget.existing != null) {
      final e = widget.existing!;
      e.name = _name.text;
      e.description = _desc.text;
      e.prompt = _prompt.text;
      e.category = _category.text.trim().isEmpty ? 'عام' : _category.text.trim();
      await store.updateSkill(e);
    } else {
      await store.addSkill(
        name: _name.text,
        description: _desc.text,
        prompt: _prompt.text,
        category: _category.text.trim().isEmpty ? 'عام' : _category.text.trim(),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          top: 16,
          left: 18,
          right: 18),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            Text(widget.existing == null ? 'مهارة جديدة' : 'تعديل المهارة',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            _field('اسم المهارة', _name, 'مثال: حجز رحلة أوبر'),
            const SizedBox(height: 12),
            _field('وصف مختصر', _desc, 'ماذا تفعل هذه المهارة'),
            const SizedBox(height: 12),
            _field('التصنيف', _category, 'تواصل / إنتاجية / نظام...'),
            const SizedBox(height: 12),
            _field('تعليمات الخبير (الأهم)', _prompt,
                'اشرح للوكيل خطوة بخطوة كيف ينفّذ هذه المهمة باحتراف',
                maxLines: 5),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('حفظ',
                    style: TextStyle(
                        color: Color(0xFF04120F),
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c, String hint,
      {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                const TextStyle(color: AppColors.textFaint, fontSize: 12),
            filled: true,
            fillColor: AppColors.bg,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.accent),
            ),
          ),
        ),
      ],
    );
  }
}
