import 'dart:convert';
import 'package:flutter/material.dart';

/// Represents a single tool the agent is allowed to invoke.
class AgentTool {
  final String name;
  final String description;
  final String paramHint; // human readable description of the parameter
  final IconData icon;
  final Color color;
  bool enabled;

  AgentTool({
    required this.name,
    required this.description,
    required this.paramHint,
    required this.icon,
    required this.color,
    this.enabled = true,
  });
}

/// Parsed AI decision — mirrors the JSON returned by Gemini.
class ToolCommand {
  final String thought;
  final String tool;
  final String? param;

  ToolCommand({required this.thought, required this.tool, this.param});

  factory ToolCommand.fromJson(String raw) {
    var clean = raw.trim();
    // Strip markdown fences
    if (clean.contains('```')) {
      clean = clean.replaceAll(RegExp(r'```(json)?', caseSensitive: false), '').trim();
    }
    // Extract the first {...} JSON object if surrounded by prose
    if (!clean.startsWith('{')) {
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start >= 0 && end > start) {
        clean = clean.substring(start, end + 1);
      }
    }
    final map = jsonDecode(clean) as Map<String, dynamic>;
    return ToolCommand(
      thought: (map['thought'] ?? '').toString(),
      tool: (map['tool'] ?? 'task_complete').toString(),
      param: map['param']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'thought': thought,
        'tool': tool,
        'param': param,
      };
}

enum StepStatus { thinking, acting, success, failed, completed, info }

/// A single entry in the agent execution log.
class AgentStep {
  final int index;
  final String thought;
  final String tool;
  final String? param;
  final StepStatus status;
  final String? result;
  final DateTime time;
  final String? screenSnapshot; // textual snapshot of the accessibility tree

  AgentStep({
    required this.index,
    required this.thought,
    required this.tool,
    this.param,
    required this.status,
    this.result,
    DateTime? time,
    this.screenSnapshot,
  }) : time = time ?? DateTime.now();
}

/// A simulated on-screen UI element (mimics the AccessibilityNodeInfo tree).
class ScreenElement {
  final String type;
  final String text;
  final bool clickable;
  final bool editable;
  final bool scrollable;
  final String? id;

  const ScreenElement({
    required this.type,
    required this.text,
    this.clickable = false,
    this.editable = false,
    this.scrollable = false,
    this.id,
  });
}

/// A predefined demo task the user can run.
class DemoTask {
  final String title;
  final String command;
  final IconData icon;
  final String targetApp;

  const DemoTask({
    required this.title,
    required this.command,
    required this.icon,
    required this.targetApp,
  });
}
