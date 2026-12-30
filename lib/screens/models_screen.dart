import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../agent/model_store.dart';
import '../ai/llm_service.dart';
import '../models/llm_models.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// The "مكتبة النماذج والمفاتيح" — add / edit / test / select AI models.
class ModelsScreen extends StatelessWidget {
  const ModelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ModelStore>();
    return SafeArea(
      child: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              const Text('مكتبة النماذج',
                  style:
                      TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(
                  'أضف مفاتيح API واختر النماذج التي سيفكّر بها الوكيل. المفاتيح تُحفظ على جهازك فقط.',
                  style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.6)),
              const SizedBox(height: 12),
              GlowPanel(
                padding: const EdgeInsets.all(12),
                borderColor: AppColors.secondary.withValues(alpha: 0.4),
                child: Row(
                  children: [
                    const Icon(Icons.public_rounded,
                        size: 18, color: AppColors.secondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                          'في المعاينة عبر المتصفح: Gemini و Groq و OpenRouter تعمل مباشرة. على جهاز أندرويد الحقيقي تعمل كل المزوّدين بلا قيود.',
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.5)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (!store.hasModels)
                _emptyState(context)
              else
                ...store.models.map((m) => _ModelCard(config: m)),
            ],
          ),
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: ElevatedButton.icon(
              onPressed: () => _openEditor(context, null),
              icon: const Icon(Icons.add_rounded, color: Color(0xFF04120F)),
              label: const Text('إضافة نموذج / مفتاح',
                  style: TextStyle(
                      color: Color(0xFF04120F),
                      fontWeight: FontWeight.w800)),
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

  Widget _emptyState(BuildContext context) {
    return GlowPanel(
      padding: const EdgeInsets.all(24),
      borderColor: AppColors.warn.withValues(alpha: 0.4),
      child: Column(
        children: [
          const Icon(Icons.vpn_key_off_rounded,
              size: 48, color: AppColors.warn),
          const SizedBox(height: 14),
          const Text('لا توجد نماذج مضافة بعد',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text(
              'أضف مفتاح API لأحد المزوّدين (Gemini مجاني تماماً) ليبدأ الوكيل بالتفكير فعلياً.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.6)),
          const SizedBox(height: 8),
          Text('احصل على مفتاح Gemini مجاني من: aistudio.google.com',
              textAlign: TextAlign.center,
              style: AppTheme.mono(size: 10.5, color: AppColors.accent)),
        ],
      ),
    );
  }

  void _openEditor(BuildContext context, ModelConfig? existing) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ModelEditorSheet(existing: existing),
    );
  }
}

class _ModelCard extends StatefulWidget {
  final ModelConfig config;
  const _ModelCard({required this.config});

  @override
  State<_ModelCard> createState() => _ModelCardState();
}

class _ModelCardState extends State<_ModelCard> {
  bool _testing = false;
  String? _testResult;
  bool? _testOk;

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final res = await const LlmService().testConnection(widget.config);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testOk = res.ok;
      _testResult = res.ok
          ? '✓ متصل (${res.latencyMs}ms) — "${res.content.trim()}"'
          : '✗ ${res.error}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ModelStore>();
    final c = widget.config;
    final isActive = store.activeId == c.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: GlowPanel(
        glow: isActive,
        borderColor: isActive
            ? AppColors.accent.withValues(alpha: 0.5)
            : AppColors.border,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: c.provider.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(c.provider.icon,
                      size: 20, color: c.provider.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                      Text(c.provider.label,
                          style: TextStyle(
                              fontSize: 10.5, color: c.provider.color)),
                    ],
                  ),
                ),
                if (isActive)
                  const StatusChip(
                      label: 'مُفعّل',
                      color: AppColors.accent,
                      icon: Icons.check_rounded),
              ],
            ),
            const SizedBox(height: 12),
            _kv('النموذج', c.modelId),
            _kv('المفتاح النشط', c.maskedKey),
            if (c.hasBackupKeys)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  children: [
                    const Icon(Icons.vpn_key_rounded,
                        size: 12, color: AppColors.success),
                    const SizedBox(width: 6),
                    Text(
                        'المفاتيح: ${c.keyCount} (رئيسي + ${c.keyCount - 1} احتياطي) — تبديل تلقائي',
                        style: AppTheme.mono(
                            size: 10, color: AppColors.success)),
                  ],
                ),
              ),
            if (c.baseUrl.isNotEmpty) _kv('Base URL', c.baseUrl),
            if (_testResult != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: (_testOk == true
                          ? AppColors.success
                          : AppColors.danger)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_testResult!,
                    style: AppTheme.mono(
                        size: 10.5,
                        color: _testOk == true
                            ? AppColors.success
                            : AppColors.danger)),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _testing ? null : _test,
                    icon: _testing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppColors.accent))
                        : const Icon(Icons.wifi_tethering_rounded,
                            size: 16, color: AppColors.accent),
                    label: Text(_testing ? 'يختبر...' : 'اختبار',
                        style: const TextStyle(
                            color: AppColors.accent, fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                        side: BorderSide(
                            color: AppColors.accent.withValues(alpha: 0.4)),
                        padding: const EdgeInsets.symmetric(vertical: 9)),
                  ),
                ),
                const SizedBox(width: 8),
                if (!isActive)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => store.setActive(c.id),
                      icon: const Icon(Icons.check_circle_outline_rounded,
                          size: 16, color: AppColors.success),
                      label: const Text('تفعيل',
                          style: TextStyle(
                              color: AppColors.success, fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color:
                                  AppColors.success.withValues(alpha: 0.4)),
                          padding: const EdgeInsets.symmetric(vertical: 9)),
                    ),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    backgroundColor: Colors.transparent,
                    isScrollControlled: true,
                    builder: (_) => ModelEditorSheet(existing: c),
                  ),
                  icon: const Icon(Icons.edit_rounded,
                      size: 18, color: AppColors.textSecondary),
                ),
                IconButton(
                  onPressed: () => store.removeModel(c.id),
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

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Text('$k: ',
              style: const TextStyle(
                  fontSize: 11.5, color: AppColors.textFaint)),
          Expanded(
            child: Text(v,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.mono(
                    size: 11, color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet to add or edit a model configuration.
class ModelEditorSheet extends StatefulWidget {
  final ModelConfig? existing;
  const ModelEditorSheet({super.key, this.existing});

  @override
  State<ModelEditorSheet> createState() => _ModelEditorSheetState();
}

class _ModelEditorSheetState extends State<ModelEditorSheet> {
  late LlmProvider _provider;
  late TextEditingController _name;
  final List<TextEditingController> _keys = [];
  late TextEditingController _model;
  late TextEditingController _baseUrl;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _provider = e?.provider ?? LlmProvider.gemini;
    _name = TextEditingController(text: e?.name ?? '');
    // seed key controllers from existing pool (or one empty field)
    final existingKeys = e?.apiKeys ?? const <String>[];
    if (existingKeys.isEmpty) {
      _keys.add(TextEditingController());
    } else {
      for (final k in existingKeys) {
        _keys.add(TextEditingController(text: k));
      }
    }
    _model = TextEditingController(
        text: e?.modelId ?? _provider.suggestedModels.firstOrNull ?? '');
    _baseUrl = TextEditingController(text: e?.baseUrl ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    for (final c in _keys) {
      c.dispose();
    }
    _model.dispose();
    _baseUrl.dispose();
    super.dispose();
  }

  void _addKeyField() {
    setState(() => _keys.add(TextEditingController()));
  }

  void _removeKeyField(int i) {
    if (_keys.length <= 1) return;
    setState(() {
      _keys[i].dispose();
      _keys.removeAt(i);
    });
  }

  void _onProviderChange(LlmProvider p) {
    setState(() {
      _provider = p;
      if (_model.text.isEmpty ||
          !LlmProvider.values
              .expand((e) => e.suggestedModels)
              .contains(_model.text)) {
        _model.text = p.suggestedModels.firstOrNull ?? '';
      } else {
        _model.text = p.suggestedModels.firstOrNull ?? _model.text;
      }
    });
  }

  Future<void> _save() async {
    final store = context.read<ModelStore>();
    final keyList = _keys
        .map((c) => c.text.trim())
        .where((k) => k.isNotEmpty)
        .toList();
    if (keyList.isEmpty || _model.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('أدخل مفتاح API واحداً على الأقل واسم النموذج'),
          backgroundColor: AppColors.danger));
      return;
    }
    if (widget.existing != null) {
      final e = widget.existing!;
      e.name = _name.text;
      e.provider = _provider;
      e.apiKeys = keyList;
      if (e.activeKeyIndex >= keyList.length) e.activeKeyIndex = 0;
      e.modelId = _model.text;
      e.baseUrl = _baseUrl.text;
      await store.updateModel(e);
    } else {
      await store.addModel(
        name: _name.text,
        provider: _provider,
        apiKeys: keyList,
        modelId: _model.text,
        baseUrl: _baseUrl.text,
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
            Text(widget.existing == null ? 'إضافة نموذج' : 'تعديل النموذج',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            const Text('المزوّد',
                style: TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: LlmProvider.values.map((p) {
                final sel = p == _provider;
                return GestureDetector(
                  onTap: () => _onProviderChange(p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: sel
                          ? p.color.withValues(alpha: 0.18)
                          : AppColors.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: sel
                              ? p.color
                              : AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(p.icon,
                            size: 15,
                            color: sel ? p.color : AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Text(p.label,
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: sel
                                    ? p.color
                                    : AppColors.textSecondary)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.link_rounded,
                      size: 13, color: AppColors.textFaint),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('المفتاح من: ${_provider.keyUrl}',
                        style: AppTheme.mono(
                            size: 10, color: AppColors.accent)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _field('اسم مميّز (اختياري)', _name, 'مثال: Gemini السريع'),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('مفاتيح API',
                    style: TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('${_keys.length}',
                      style: AppTheme.mono(
                          size: 10, color: AppColors.accent)),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                      _obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 18,
                      color: AppColors.textSecondary),
                  tooltip: 'إظهار/إخفاء',
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
                'الأول رئيسي، والباقي احتياطي. عند نفاد حصة مفتاح ينتقل الوكيل للتالي تلقائياً.',
                style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textFaint,
                    height: 1.5)),
            const SizedBox(height: 8),
            ..._keys.asMap().entries.map((entry) {
              final i = entry.key;
              final ctrl = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      alignment: Alignment.center,
                      child: Text(i == 0 ? '★' : '${i + 1}',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: i == 0
                                  ? AppColors.accent
                                  : AppColors.textFaint)),
                    ),
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        obscureText: _obscure,
                        style: AppTheme.mono(size: 12),
                        decoration: InputDecoration(
                          hintText: i == 0
                              ? 'المفتاح الرئيسي'
                              : 'مفتاح احتياطي ${i + 1}',
                          hintStyle: const TextStyle(
                              color: AppColors.textFaint, fontSize: 11.5),
                          filled: true,
                          fillColor: AppColors.bg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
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
                            borderSide:
                                const BorderSide(color: AppColors.accent),
                          ),
                        ),
                      ),
                    ),
                    if (_keys.length > 1)
                      IconButton(
                        onPressed: () => _removeKeyField(i),
                        icon: const Icon(Icons.remove_circle_outline_rounded,
                            size: 18, color: AppColors.danger),
                      ),
                  ],
                ),
              );
            }),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _addKeyField,
                icon: const Icon(Icons.add_rounded,
                    size: 16, color: AppColors.accent),
                label: const Text('إضافة مفتاح احتياطي',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.accent)),
              ),
            ),
            const SizedBox(height: 12),
            _field('معرّف النموذج', _model, 'model id'),
            if (_provider.suggestedModels.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _provider.suggestedModels.map((m) {
                  return ActionChip(
                    label: Text(m, style: const TextStyle(fontSize: 10.5)),
                    backgroundColor: AppColors.bg,
                    side: BorderSide(color: AppColors.border),
                    onPressed: () => setState(() => _model.text = m),
                  );
                }).toList(),
              ),
            ],
            if (_provider == LlmProvider.custom) ...[
              const SizedBox(height: 12),
              _field('Base URL', _baseUrl,
                  'https://your-endpoint/v1'),
            ],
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
      {bool obscure = false, Widget? suffix}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          obscureText: obscure,
          style: AppTheme.mono(size: 12.5),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                const TextStyle(color: AppColors.textFaint, fontSize: 12),
            filled: true,
            fillColor: AppColors.bg,
            suffixIcon: suffix,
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
