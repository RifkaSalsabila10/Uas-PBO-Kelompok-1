import 'package:flutter/material.dart';

import '../../../menu/back_to_menu_button.dart';
import '../../models/app_user.dart';
import '../../widgets/profile_panel.dart';
import 'admin_overview_screen.dart';
import 'question_list_screen.dart';
import 'user_list_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    required this.user,
    required this.onLogout,
    this.onSwitchMode,
    this.switchLabel,
  });

  final AppUser user;
  final VoidCallback onLogout;
  final VoidCallback? onSwitchMode;
  final String? switchLabel;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;
  int _refreshToken = 0;

  void _onQuestionChanged() {
    setState(() => _refreshToken++);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = <Widget>[
      AdminOverviewScreen(
        user: widget.user,
        refreshToken: _refreshToken,
        onOpenQuestions: () => setState(() => _index = 1),
        onOpenUsers: () => setState(() => _index = 2),
      ),
      QuestionListScreen(onChanged: _onQuestionChanged),
      const UserListScreen(),
      Scaffold(
        appBar: AppBar(leading: const BackToMenuButton(), title: const Text('Profil Admin')),
        body: ProfilePanel(
          user: widget.user,
          onLogout: widget.onLogout,
          onSwitchMode: widget.onSwitchMode,
          switchLabel: widget.switchLabel,
        ),
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int value) => setState(() => _index = value),
        destinations: const <NavigationDestination>[
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.quiz_outlined), selectedIcon: Icon(Icons.quiz_rounded), label: 'Soal'),
          NavigationDestination(icon: Icon(Icons.group_outlined), selectedIcon: Icon(Icons.group_rounded), label: 'Pengguna'),
          NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
        ],
      ),
    );
  }
}
