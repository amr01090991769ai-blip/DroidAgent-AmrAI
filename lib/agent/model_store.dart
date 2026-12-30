import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/llm_models.dart';

/// Persistent library of AI model connections (keys + models).
/// This is the "مكتبة إضافة المفاتيح والنماذج" the user asked for.
class ModelStore extends ChangeNotifier {
  static const _kModels = 'droidagent.models.v1';
  static const _kActive = 'droidagent.activeModel.v1';

  final List<ModelConfig> _models = [];
  String? _activeId;
  bool _loaded = false;

  List<ModelConfig> get models => List.unmodifiable(_models);
  bool get isLoaded => _loaded;
  bool get hasModels => _models.isNotEmpty;

  ModelConfig? get active {
    if (_models.isEmpty) return null;
    return _models.firstWhere(
      (m) => m.id == _activeId,
      orElse: () => _models.first,
    );
  }

  String? get activeId => active?.id;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kModels);
    _models.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List;
        for (final e in list) {
          _models.add(ModelConfig.fromJson(e as Map<String, dynamic>));
        }
      } catch (_) {}
    }
    _activeId = prefs.getString(_kActive);
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kModels, jsonEncode(_models.map((m) => m.toJson()).toList()));
    if (_activeId != null) {
      await prefs.setString(_kActive, _activeId!);
    }
  }

  String _newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  Future<ModelConfig> addModel({
    required String name,
    required LlmProvider provider,
    required List<String> apiKeys,
    required String modelId,
    String baseUrl = '',
  }) async {
    final keys =
        apiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    final cfg = ModelConfig(
      id: _newId(),
      name: name.trim().isEmpty ? '${provider.label} · $modelId' : name.trim(),
      provider: provider,
      apiKeys: keys,
      modelId: modelId.trim(),
      baseUrl: baseUrl.trim(),
    );
    _models.add(cfg);
    _activeId ??= cfg.id;
    await _persist();
    notifyListeners();
    return cfg;
  }

  /// Rotate the active model to its next backup key (called on quota/auth
  /// failure). Returns true if a rotation happened.
  Future<bool> rotateActiveKey() async {
    final m = active;
    if (m == null) return false;
    final rotated = m.rotateKey();
    if (rotated) {
      await _persist();
      notifyListeners();
    }
    return rotated;
  }

  Future<void> updateModel(ModelConfig cfg) async {
    final i = _models.indexWhere((m) => m.id == cfg.id);
    if (i >= 0) {
      _models[i] = cfg;
      await _persist();
      notifyListeners();
    }
  }

  Future<void> removeModel(String id) async {
    _models.removeWhere((m) => m.id == id);
    if (_activeId == id) {
      _activeId = _models.isNotEmpty ? _models.first.id : null;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> setActive(String id) async {
    _activeId = id;
    await _persist();
    notifyListeners();
  }
}
