import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/skill.dart';

/// Persistent library of reusable skills. Ships with built-in skills and lets
/// the user define their own (each is a saved goal + expert instructions the
/// agent executes autonomously).
class SkillStore extends ChangeNotifier {
  static const _kSkills = 'droidagent.skills.v1';

  final List<Skill> _skills = [];
  bool _loaded = false;

  List<Skill> get skills => List.unmodifiable(_skills);
  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSkills);
    _skills.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List;
        for (final e in list) {
          _skills.add(Skill.fromJson(e as Map<String, dynamic>));
        }
      } catch (_) {}
    }
    // Seed built-in skills the first time (or if user removed all).
    if (_skills.where((s) => s.builtIn).isEmpty) {
      _skills.insertAll(0, BuiltInSkills.all());
      await _persist();
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kSkills, jsonEncode(_skills.map((s) => s.toJson()).toList()));
  }

  String _newId() =>
      'skill_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Future<Skill> addSkill({
    required String name,
    required String description,
    required String prompt,
    String category = 'عام',
    IconData icon = Icons.bolt_rounded,
  }) async {
    final s = Skill(
      id: _newId(),
      name: name.trim(),
      description: description.trim(),
      prompt: prompt.trim(),
      category: category,
      icon: icon,
    );
    _skills.add(s);
    await _persist();
    notifyListeners();
    return s;
  }

  Future<void> updateSkill(Skill s) async {
    final i = _skills.indexWhere((e) => e.id == s.id);
    if (i >= 0) {
      _skills[i] = s;
      await _persist();
      notifyListeners();
    }
  }

  Future<void> removeSkill(String id) async {
    _skills.removeWhere((s) => s.id == id);
    await _persist();
    notifyListeners();
  }

  List<String> get categories =>
      _skills.map((s) => s.category).toSet().toList();
}
