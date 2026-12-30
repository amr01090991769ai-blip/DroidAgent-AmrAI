import 'package:flutter/material.dart';

/// Supported LLM providers. Each has a distinct REST protocol.
enum LlmProvider { gemini, openai, openrouter, groq, custom }

extension LlmProviderX on LlmProvider {
  String get id => name;

  String get label {
    switch (this) {
      case LlmProvider.gemini:
        return 'Google Gemini';
      case LlmProvider.openai:
        return 'OpenAI';
      case LlmProvider.openrouter:
        return 'OpenRouter';
      case LlmProvider.groq:
        return 'Groq';
      case LlmProvider.custom:
        return 'مخصّص (OpenAI-compatible)';
    }
  }

  IconData get icon {
    switch (this) {
      case LlmProvider.gemini:
        return Icons.auto_awesome_rounded;
      case LlmProvider.openai:
        return Icons.blur_on_rounded;
      case LlmProvider.openrouter:
        return Icons.hub_rounded;
      case LlmProvider.groq:
        return Icons.flash_on_rounded;
      case LlmProvider.custom:
        return Icons.settings_ethernet_rounded;
    }
  }

  Color get color {
    switch (this) {
      case LlmProvider.gemini:
        return const Color(0xFF4A90E2);
      case LlmProvider.openai:
        return const Color(0xFF10A37F);
      case LlmProvider.openrouter:
        return const Color(0xFF7C5CFF);
      case LlmProvider.groq:
        return const Color(0xFFFF6B35);
      case LlmProvider.custom:
        return const Color(0xFF8A97AB);
    }
  }

  String get keyUrl {
    switch (this) {
      case LlmProvider.gemini:
        return 'aistudio.google.com/app/apikey';
      case LlmProvider.openai:
        return 'platform.openai.com/api-keys';
      case LlmProvider.openrouter:
        return 'openrouter.ai/keys';
      case LlmProvider.groq:
        return 'console.groq.com/keys';
      case LlmProvider.custom:
        return 'أدخل الـ Base URL يدوياً';
    }
  }

  /// Suggested model ids for the picker.
  List<String> get suggestedModels {
    switch (this) {
      case LlmProvider.gemini:
        return [
          'gemini-1.5-flash-latest',
          'gemini-1.5-pro-latest',
          'gemini-2.0-flash-exp',
        ];
      case LlmProvider.openai:
        return ['gpt-4o-mini', 'gpt-4o', 'gpt-3.5-turbo'];
      case LlmProvider.openrouter:
        return [
          'google/gemini-flash-1.5',
          'openai/gpt-4o-mini',
          'anthropic/claude-3.5-sonnet',
          'meta-llama/llama-3.1-8b-instruct:free',
        ];
      case LlmProvider.groq:
        return [
          'llama-3.3-70b-versatile',
          'llama-3.1-8b-instant',
          'mixtral-8x7b-32768',
        ];
      case LlmProvider.custom:
        return [];
    }
  }
}

/// A user-configured AI model connection (persisted).
///
/// Supports a POOL of API keys (a primary + unlimited backups). When one key
/// hits its quota or errors, the store rotates to the next automatically, so a
/// single Gemini model can carry e.g. 30 backup keys and never stop.
class ModelConfig {
  final String id; // uuid-ish
  String name; // friendly display name
  LlmProvider provider;
  List<String> apiKeys; // key pool: [primary, backup1, backup2, ...]
  int activeKeyIndex; // which key is currently in use
  String modelId;
  String baseUrl; // used for custom / override

  ModelConfig({
    required this.id,
    required this.name,
    required this.provider,
    required this.apiKeys,
    required this.modelId,
    this.activeKeyIndex = 0,
    this.baseUrl = '',
  });

  /// The key currently in use.
  String get apiKey {
    if (apiKeys.isEmpty) return '';
    final i = activeKeyIndex.clamp(0, apiKeys.length - 1);
    return apiKeys[i].trim();
  }

  int get keyCount => apiKeys.where((k) => k.trim().isNotEmpty).length;
  bool get hasBackupKeys => keyCount > 1;

  /// Rotate to the next non-empty key. Returns false if no other key exists.
  bool rotateKey() {
    if (apiKeys.length <= 1) return false;
    final start = activeKeyIndex;
    for (var step = 1; step < apiKeys.length; step++) {
      final next = (start + step) % apiKeys.length;
      if (apiKeys[next].trim().isNotEmpty) {
        activeKeyIndex = next;
        return true;
      }
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'provider': provider.id,
        'apiKeys': apiKeys,
        'activeKeyIndex': activeKeyIndex,
        'modelId': modelId,
        'baseUrl': baseUrl,
      };

  factory ModelConfig.fromJson(Map<String, dynamic> j) {
    // Backward compat: old configs stored a single 'apiKey'.
    List<String> keys;
    if (j['apiKeys'] is List) {
      keys = (j['apiKeys'] as List).map((e) => e.toString()).toList();
    } else if (j['apiKey'] != null) {
      keys = [j['apiKey'].toString()];
    } else {
      keys = [];
    }
    return ModelConfig(
      id: j['id'] as String,
      name: j['name'] as String,
      provider: LlmProvider.values.firstWhere(
        (p) => p.id == j['provider'],
        orElse: () => LlmProvider.gemini,
      ),
      apiKeys: keys,
      activeKeyIndex: (j['activeKeyIndex'] as num?)?.toInt() ?? 0,
      modelId: j['modelId'] as String? ?? '',
      baseUrl: j['baseUrl'] as String? ?? '',
    );
  }

  String get maskedKey {
    final k = apiKey;
    if (k.length <= 8) return '••••••';
    return '${k.substring(0, 4)}••••${k.substring(k.length - 4)}';
  }
}

/// Result of a chat/generation call.
class LlmResult {
  final bool ok;
  final String content;
  final String? error;
  final int? latencyMs;

  /// HTTP status if the call reached the server (used to decide key rotation).
  final int? statusCode;

  LlmResult(
      {required this.ok,
      this.content = '',
      this.error,
      this.latencyMs,
      this.statusCode});

  /// True when the failure is likely a per-key issue (quota / auth / rate
  /// limit) and rotating to a backup key is worth trying.
  bool get isKeyExhausted {
    if (statusCode == 429 || statusCode == 401 || statusCode == 403) {
      return true;
    }
    final e = (error ?? '').toLowerCase();
    return e.contains('quota') ||
        e.contains('rate limit') ||
        e.contains('rate_limit') ||
        e.contains('exceeded') ||
        e.contains('insufficient') ||
        e.contains('resource_exhausted') ||
        e.contains('permission') ||
        e.contains('invalid api key') ||
        e.contains('api key not valid') ||
        e.contains('unauthorized');
  }
}
