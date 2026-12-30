import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'agent/agent_controller.dart';
import 'agent/model_store.dart';
import 'agent/skill_store.dart';
import 'screens/dashboard_screen.dart';
import 'screens/models_screen.dart';
import 'screens/skills_screen.dart';
import 'screens/tools_screen.dart';
import 'screens/terminal_screen.dart';
import 'screens/system_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const DroidAgentApp());
}

class DroidAgentApp extends StatelessWidget {
  const DroidAgentApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ModelStore()..load();
    final skills = SkillStore()..load();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ModelStore>.value(value: store),
        ChangeNotifierProvider<SkillStore>.value(value: skills),
        ChangeNotifierProvider<AgentController>(
          create: (_) => AgentController(modelStore: store),
        ),
      ],
      child: MaterialApp(
        title: 'DroidAgent',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        locale: const Locale('ar'),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: const RootShell(),
      ),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> with WidgetsBindingObserver {
  int _index = 0;

  late final List<Widget> _screens = [
    const DashboardScreen(),
    const ModelsScreen(),
    SkillsScreen(onRun: () => setState(() => _index = 0)),
    const ToolsScreen(),
    const TerminalScreen(),
    const SystemScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check permissions + refresh real device time when user returns.
    if (state == AppLifecycleState.resumed) {
      final agent = context.read<AgentController>();
      agent.recheckPermissions();
      agent.refreshContext();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ModelStore>();
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppColors.surface,
            indicatorColor: AppColors.accent.withValues(alpha: 0.15),
            labelTextStyle: WidgetStateProperty.all(
              const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            height: 66,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon:
                    Icon(Icons.dashboard_rounded, color: AppColors.accent),
                label: 'الوكيل',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: !store.hasModels,
                  smallSize: 8,
                  backgroundColor: AppColors.warn,
                  child: const Icon(Icons.smart_toy_outlined),
                ),
                selectedIcon:
                    const Icon(Icons.smart_toy_rounded, color: AppColors.accent),
                label: 'النماذج',
              ),
              const NavigationDestination(
                icon: Icon(Icons.bolt_outlined),
                selectedIcon:
                    Icon(Icons.bolt_rounded, color: AppColors.accent),
                label: 'المهارات',
              ),
              const NavigationDestination(
                icon: Icon(Icons.build_outlined),
                selectedIcon:
                    Icon(Icons.build_rounded, color: AppColors.accent),
                label: 'الأدوات',
              ),
              const NavigationDestination(
                icon: Icon(Icons.terminal_outlined),
                selectedIcon:
                    Icon(Icons.terminal_rounded, color: AppColors.accent),
                label: 'الطرفية',
              ),
              const NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon:
                    Icon(Icons.tune_rounded, color: AppColors.accent),
                label: 'النظام',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
