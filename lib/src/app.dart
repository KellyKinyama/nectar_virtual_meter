import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/meter_controller.dart';
import 'ui/admin_page.dart';
import 'ui/apply_token_page.dart';
import 'ui/dashboard_page.dart';
import 'ui/log_page.dart';
import 'ui/setup_page.dart';

class MeterApp extends StatelessWidget {
  const MeterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nectar Virtual Meter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ),
      ),
      home: const _Shell(),
    );
  }
}

class _Shell extends ConsumerStatefulWidget {
  const _Shell();

  @override
  ConsumerState<_Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<_Shell> {
  int _index = 0;

  static const _tabs = <_Tab>[
    _Tab('Dashboard', Icons.dashboard, DashboardPage()),
    _Tab('Apply', Icons.input, ApplyTokenPage()),
    _Tab('Log', Icons.list_alt, LogPage()),
    _Tab('Setup', Icons.settings_input_component, SetupPage()),
    _Tab('Admin', Icons.admin_panel_settings, AdminPage()),
  ];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(meterControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nectar Virtual Meter'),
        bottom: state.isLoading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Storage error: $e'),
          ),
        ),
        data: (_) => IndexedStack(
          index: _index,
          children: _tabs.map((t) => t.body).toList(),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final t in _tabs)
            NavigationDestination(icon: Icon(t.icon), label: t.label),
        ],
      ),
    );
  }
}

class _Tab {
  final String label;
  final IconData icon;
  final Widget body;
  const _Tab(this.label, this.icon, this.body);
}
