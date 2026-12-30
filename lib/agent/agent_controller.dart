import 'dart:async';
import 'package:flutter/foundation.dart';
import '../ai/llm_service.dart';
import '../models/agent_models.dart';
import '../models/llm_models.dart';
import '../models/tool_registry.dart';
import 'device_controller.dart';
import 'model_store.dart';

enum AgentState { idle, running, paused, completed, failed }

/// The REAL brain of DroidAgent.
///
/// It runs a genuine ReAct loop: each step it sends the goal + current screen
/// to the ACTUAL configured LLM (via [LlmService]), parses the model's JSON
/// tool decision, executes it against [AndroidEnv], and repeats until the
/// model calls `task_complete`. No scripted answers — the model drives.
class AgentController extends ChangeNotifier {
  static const int maxSteps = 25;
  // repeated-action guard
  String? _lastAction;
  int _repeatCount = 0;

  final ModelStore modelStore;
  final LlmService _llm = const LlmService();
  final DeviceController device = DeviceController();

  AgentController({required this.modelStore}) {
    _refreshCapabilities();
    // Let the floating overlay's "Stop" button stop the running task.
    device.setStopHandler(stop);
  }

  bool nativeMode = false;
  List<ScreenElement> _screen = const [];
  DeviceContext? _ctx;

  DeviceContext? get deviceContextInfo => _ctx;

  Future<void> _refreshCapabilities() async {
    nativeMode = device.isNativeAvailable;
    accessibilityGranted = await device.isAccessibilityEnabled();
    overlayGranted = await device.isOverlayGranted();
    _ctx = await device.deviceContext();
    notifyListeners();
  }

  /// Refresh the real device context (time/battery). Cheap; call on resume.
  Future<void> refreshContext() async {
    _ctx = await device.deviceContext();
    notifyListeners();
  }

  /// Re-check permissions (call when returning from system settings).
  Future<void> recheckPermissions() async {
    accessibilityGranted = await device.isAccessibilityEnabled();
    overlayGranted = await device.isOverlayGranted();
    notifyListeners();
  }

  AgentState state = AgentState.idle;
  String currentGoal = '';
  String? _skillPrompt; // extra expert instructions when running a skill
  final List<AgentStep> steps = [];
  final List<AgentTool> tools = ToolRegistry.defaults();

  String statusMessage = 'الوكيل جاهز — أضف نموذجاً وأدخل أمراً';
  String currentThought = '';
  bool listening = false;

  // permissions (device-side)
  bool accessibilityGranted = true;
  bool overlayGranted = true;
  bool micGranted = true;

  bool _stopRequested = false;
  int _stepIndex = 0;

  List<ScreenElement> get currentScreen => _screen;
  bool get isRunning => state == AgentState.running;
  bool get isBusy => state == AgentState.running || state == AgentState.paused;
  bool get hasActiveModel => modelStore.active != null;
  int get enabledToolsCount => tools.where((t) => t.enabled).length;

  void toggleTool(AgentTool tool) {
    tool.enabled = !tool.enabled;
    notifyListeners();
  }

  void setListening(bool v) {
    listening = v;
    notifyListeners();
  }

  Future<void> togglePermission(String which) async {
    if (nativeMode) {
      // On device: open the relevant system settings screen.
      switch (which) {
        case 'a11y':
          await device.openAccessibilitySettings();
          break;
        case 'overlay':
          await device.openOverlaySettings();
          break;
        case 'mic':
          micGranted = !micGranted;
          notifyListeners();
          break;
      }
      return;
    }
    // Preview mode: just toggle the flags.
    switch (which) {
      case 'a11y':
        accessibilityGranted = !accessibilityGranted;
        break;
      case 'overlay':
        overlayGranted = !overlayGranted;
        break;
      case 'mic':
        micGranted = !micGranted;
        break;
    }
    notifyListeners();
  }

  Future<void> startFloatingWidget() => device.startFloating();
  Future<void> stopFloatingWidget() => device.stopFloating();

  String _buildSystemPrompt() {
    final toolLines = tools
        .where((t) => t.enabled)
        .map((t) => '- ${t.name}: ${t.description} (المعامل: ${t.paramHint})')
        .join('\n');
    final ctx = _ctx;
    final ctxBlock = ctx != null
        ? '''

سياق الجهاز الحقيقي الآن (استخدمه دائماً ولا تخمّن أبداً):
${ctx.describe()}
'''
        : '';
    final skillBlock = (_skillPrompt != null && _skillPrompt!.trim().isNotEmpty)
        ? '''

تعليمات المهارة الخبيرة (اتبعها بدقة لإنجاز هذه المهمة):
${_skillPrompt!.trim()}
'''
        : '';
    return '''
أنت DroidAgent، وكيل تحكّم مستقل من فريق Omar AI، يتحكم في هاتف أندرويد بالكامل.
تتلقى هدف المستخدم + سياق الجهاز الحقيقي + حالة الشاشة، وتختار إجراءً واحداً فقط في كل خطوة (نمط ReAct).
$ctxBlock
الأدوات المتاحة لك:
$toolLines
$skillBlock
قواعد الدقة (إلزامية):
1. أخرج ردك بصيغة JSON فقط، بدون أي نص إضافي أو علامات markdown.
2. الصيغة: {"thought":"تفكيرك بالعربية","tool":"اسم_الأداة","param":"المعامل أو null"}
3. الوقت: لا تخمّن الوقت أبداً. استخدم "الوقت الحالي الآن بالضبط" من سياق الجهاز. 
   - لأي مهمة زمنية نسبية (بعد X دقيقة/ساعة) احسبها من الوقت الحقيقي الحالي بدقة.
   - مثال: لو الوقت الآن 02:40 و"بعد 5 دقائق" ⇒ الوقت المطلوب 02:45 (وليس 06:05).
4. للمنبّه: استخدم أداة set_alarm بصيغة "HH:mm|الرسالة" مباشرةً (أدق وأسرع من تصفّح الشاشة).
   للمؤقّت: استخدم set_timer بعدد الثواني.
5. للتحقق أو التحكّم السريع استخدم run_shell (محرّك نظام مدمج داخل التطبيق، بدون تطبيق خارجي).
   - يُرجع لك المخرجات الحقيقية (stdout/stderr/exit_code) فاقرأها واستخدمها في قرارك التالي.
   - أمثلة مفيدة: getprop ro.product.model · dumpsys battery · pm list packages · settings get system screen_brightness
   - إن كان أمر النظام أسرع وأدق من تصفّح الشاشة، فضّله.
6. نفّذ خطوة واحدة منطقية في كل مرة بناءً على ما تراه فعلاً.
7. عند إتمام الهدف تماماً، استخدم tool="task_complete" مع param=رسالة نجاح واضحة.
8. لا تكرر نفس الإجراء الفاشل؛ إن علِقت استخدم press_back أو take_screenshot_and_analyze.
''';
  }

  /// Run a saved skill autonomously. The skill's expert prompt is injected as
  /// additional guidance while the user's intent stays the driver.
  Future<void> runSkill({
    required String skillName,
    required String skillPrompt,
    String userGoal = '',
  }) async {
    final goal = userGoal.trim().isEmpty ? skillName : userGoal.trim();
    await startTask(goal, skillPrompt: skillPrompt);
  }

  Future<void> startTask(String command, {String? skillPrompt}) async {
    if (command.trim().isEmpty) return;
    final model = modelStore.active;
    if (model == null || model.apiKey.trim().isEmpty) {
      statusMessage = '⚠️ لا يوجد نموذج مُفعّل. أضف مفتاح API من تبويب "النماذج".';
      state = AgentState.failed;
      notifyListeners();
      return;
    }

    // On a real device, require accessibility to be enabled.
    if (nativeMode && !accessibilityGranted) {
      statusMessage = '⚠️ فعّل خدمة الوصول أولاً من تبويب "النظام" ليتحكم الوكيل في الهاتف.';
      state = AgentState.failed;
      notifyListeners();
      return;
    }

    reset(keepGoal: false);
    _skillPrompt = skillPrompt; // set AFTER reset so it isn't cleared
    currentGoal = command.trim();
    device.resetSim();
    // Always refresh the REAL time/context before planning (accuracy fix).
    _ctx = await device.deviceContext();
    _stopRequested = false;
    _stepIndex = 0;
    state = AgentState.running;
    statusMessage = 'الوكيل يعمل عبر ${model.name}...';
    _addStep(AgentStep(
      index: 0,
      thought: 'استلمت الأمر: "$currentGoal". سأحلل الشاشة وأخطط باستخدام ${model.name}.',
      tool: 'init',
      status: StepStatus.info,
      result: 'بدء المهمة',
    ));

    // Launch the floating status overlay so the user can watch the agent
    // work from OUTSIDE the app (above every other screen).
    if (nativeMode && overlayGranted) {
      await device.startFloating();
      await device.updateFloating(
        title: 'DroidAgent · Omar AI',
        step: 'بدء المهمة: $currentGoal',
        state: 'running',
      );
    }

    await _runLoop(model);
  }

  Future<void> _runLoop(ModelConfig model) async {
    final system = _buildSystemPrompt();
    // conversation memory (ReAct trace)
    final history = <ChatMessage>[ChatMessage('system', system)];

    while (state == AgentState.running && _stepIndex < maxSteps) {
      if (_stopRequested) break;

      // wait while paused
      while (state == AgentState.paused && !_stopRequested) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
      if (_stopRequested || state != AgentState.running) break;

      _stepIndex++;
      currentThought = 'الخطوة $_stepIndex: أقرأ الشاشة وأرسلها إلى النموذج...';
      statusMessage = 'الوكيل يفكّر عبر ${model.name} (ReAct)...';
      notifyListeners();

      // Read the REAL (or simulated) screen.
      final snapshot = await device.captureScreen();
      _screen = snapshot.elements;
      final screenDesc = snapshot.description;
      notifyListeners();

      final userMsg = '''
هدف المستخدم: "$currentGoal"

حالة الشاشة الآن:
$screenDesc

اختر الإجراء التالي الآن (JSON فقط).''';
      history.add(ChatMessage('user', userMsg));

      var result = await _llm.chat(config: model, messages: history);

      // Auto key-rotation: if the current key is exhausted/blocked, switch to
      // a backup key and retry the same step transparently.
      if (!result.ok && result.isKeyExhausted && model.hasBackupKeys) {
        final maxRotations = model.keyCount;
        var rotations = 0;
        while (!result.ok &&
            result.isKeyExhausted &&
            rotations < maxRotations &&
            await modelStore.rotateActiveKey()) {
          rotations++;
          _addStep(AgentStep(
            index: _stepIndex,
            thought:
                'المفتاح الحالي وصل الحد/محظور. أبدّل تلقائياً إلى مفتاح احتياطي (#${model.activeKeyIndex + 1}).',
            tool: 'key_rotate',
            status: StepStatus.info,
            result: 'تبديل المفتاح',
          ));
          statusMessage = 'تبديل مفتاح API احتياطي...';
          notifyListeners();
          result = await _llm.chat(config: model, messages: history);
        }
      }

      if (!result.ok) {
        _addStep(AgentStep(
          index: _stepIndex,
          thought: 'فشل الاتصال بالنموذج.',
          tool: 'error',
          status: StepStatus.failed,
          result: result.error ?? 'خطأ غير معروف',
        ));
        _finish(success: false, message: 'خطأ في النموذج: ${result.error}');
        return;
      }

      history.add(ChatMessage('assistant', result.content));

      ToolCommand cmd;
      try {
        cmd = ToolCommand.fromJson(result.content);
      } catch (e) {
        // Ask the model to retry with clean JSON, but guard against loops
        _addStep(AgentStep(
          index: _stepIndex,
          thought: 'رد النموذج ليس JSON صالحاً، سأحاول مرة أخرى.',
          tool: 'parse_error',
          status: StepStatus.failed,
          result: result.content.length > 120
              ? '${result.content.substring(0, 120)}...'
              : result.content,
        ));
        history.add(const ChatMessage('user',
            'ردك لم يكن JSON صالحاً. أعد الرد بصيغة JSON فقط: {"thought":"...","tool":"...","param":"..."}'));
        notifyListeners();
        continue;
      }

      final param = (cmd.param == null ||
              cmd.param!.toLowerCase() == 'null' ||
              cmd.param!.isEmpty)
          ? null
          : cmd.param;

      if (cmd.tool == 'task_complete') {
        _addStep(AgentStep(
          index: _stepIndex,
          thought: cmd.thought,
          tool: 'task_complete',
          param: param,
          status: StepStatus.completed,
          result: param ?? 'اكتملت المهمة',
          screenSnapshot: screenDesc,
        ));
        _finish(success: true, message: param ?? 'اكتملت المهمة بنجاح ✅');
        return;
      }

      // get_datetime is answered locally with the REAL device context.
      if (cmd.tool == 'get_datetime') {
        _ctx = await device.deviceContext();
        final info = _ctx?.describe() ?? 'غير متاح';
        _addStep(AgentStep(
          index: _stepIndex,
          thought: cmd.thought,
          tool: 'get_datetime',
          status: StepStatus.success,
          result: info,
        ));
        history.add(ChatMessage('user', 'الوقت والسياق الحقيقي:\n$info'));
        statusMessage = 'قرأ الوقت الحقيقي: ${_ctx?.hhmm ?? ''}';
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 300));
        continue;
      }

      // handle wait locally (no need to hit the device)
      if (cmd.tool == 'wait') {
        final secs = int.tryParse(param ?? '1') ?? 1;
        _addStep(AgentStep(
          index: _stepIndex,
          thought: cmd.thought,
          tool: 'wait',
          param: param,
          status: StepStatus.success,
          result: 'انتظر $secs ثانية لتحميل الشاشة',
        ));
        await Future.delayed(Duration(seconds: secs.clamp(1, 8)));
        final w = await device.captureScreen();
        _screen = w.elements;
        history.add(ChatMessage('user', 'بعد الانتظار، حالة الشاشة:\n${w.description}'));
        notifyListeners();
        continue;
      }

      // repeated-action guard: if the model keeps doing the exact same thing,
      // nudge it to try a different approach instead of looping forever.
      final actionKey = '${cmd.tool}|${param ?? ''}';
      if (actionKey == _lastAction) {
        _repeatCount++;
      } else {
        _repeatCount = 0;
        _lastAction = actionKey;
      }
      if (_repeatCount >= 2) {
        _addStep(AgentStep(
          index: _stepIndex,
          thought: 'تكرّر نفس الإجراء دون تقدّم. سأطلب نهجاً مختلفاً.',
          tool: 'loop_guard',
          status: StepStatus.info,
          result: 'كسر حلقة التكرار',
        ));
        history.add(ChatMessage('user',
            'لاحظت أنك كررت نفس الإجراء "$actionKey" عدة مرات دون تقدّم. '
            'جرّب نهجاً مختلفاً تماماً: استخدم أداة أخرى (مثل run_shell أو '
            'press_back أو take_screenshot_and_analyze) أو أنهِ المهمة إن اكتملت.'));
        _repeatCount = 0;
        notifyListeners();
        continue;
      }

      // execute the tool on the REAL device (or simulator on web)
      final actionResult = await device.execute(cmd.tool, param);
      currentThought = cmd.thought;
      // small settle time then re-read screen for the log snapshot
      await Future.delayed(const Duration(milliseconds: 500));
      final after = await device.captureScreen();
      _screen = after.elements;
      _addStep(AgentStep(
        index: _stepIndex,
        thought: cmd.thought,
        tool: cmd.tool,
        param: param,
        status: StepStatus.success,
        result: actionResult,
        screenSnapshot: after.description,
      ));
      statusMessage = 'نُفّذ: ${cmd.tool}${param != null ? ' → $param' : ''}';

      // reflect the live step on the floating overlay
      if (nativeMode && overlayGranted) {
        await device.updateFloating(
          step: '${cmd.thought}\n➤ ${cmd.tool}${param != null ? ' · $param' : ''}',
          state: 'running',
        );
      }

      // feed the tool result back to the model as an observation
      history.add(ChatMessage('user', 'نتيجة الإجراء: $actionResult'));

      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 400));
    }

    if (state == AgentState.running) {
      _finish(
          success: false,
          message: 'توقف بعد $_stepIndex خطوة دون إكمال (الحد الأقصى).');
    }
  }

  void _addStep(AgentStep s) {
    steps.add(s);
    notifyListeners();
  }

  void _finish({required bool success, String? message}) {
    state = success ? AgentState.completed : AgentState.failed;
    statusMessage = message ?? (success ? 'اكتملت المهمة ✅' : 'فشلت المهمة');
    currentThought = statusMessage;
    // update the floating overlay with the final state
    if (nativeMode && overlayGranted) {
      device.updateFloating(
        step: statusMessage,
        state: success ? 'done' : 'error',
      );
    }
    notifyListeners();
  }

  void pause() {
    if (state != AgentState.running) return;
    state = AgentState.paused;
    statusMessage = 'الوكيل متوقف مؤقتاً';
    notifyListeners();
  }

  void resume() {
    if (state != AgentState.paused) return;
    state = AgentState.running;
    statusMessage = 'استئناف التنفيذ...';
    notifyListeners();
  }

  void stop() {
    if (state == AgentState.running || state == AgentState.paused) {
      _stopRequested = true;
      state = AgentState.failed;
      statusMessage = 'أوقف المستخدم المهمة';
      currentThought = statusMessage;
      _addStep(AgentStep(
        index: _stepIndex + 1,
        thought: 'أوقف المستخدم التنفيذ يدوياً.',
        tool: 'stop',
        status: StepStatus.failed,
        result: 'تم الإيقاف',
      ));
      if (nativeMode && overlayGranted) {
        device.updateFloating(step: 'أوقف المستخدم المهمة', state: 'idle');
      }
    }
  }

  void reset({bool keepGoal = true}) {
    _stopRequested = true;
    _stepIndex = 0;
    _lastAction = null;
    _repeatCount = 0;
    steps.clear();
    device.resetSim();
    _screen = const [];
    state = AgentState.idle;
    currentThought = '';
    statusMessage = hasActiveModel
        ? 'الوكيل جاهز — أدخل أمراً للبدء'
        : 'أضف نموذجاً ومفتاح API من تبويب "النماذج"';
    if (!keepGoal) {
      currentGoal = '';
      _skillPrompt = null;
    }
    notifyListeners();
  }
}
