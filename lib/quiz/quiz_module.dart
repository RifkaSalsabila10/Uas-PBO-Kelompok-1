import 'package:flutter/material.dart';

import '../app_config.dart';
import '../menu/back_to_menu_button.dart';
import 'core/app_theme.dart';
import 'core/password_hasher.dart';
import 'models/app_user.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/user/user_shell.dart';
import 'services/database_service.dart';

/// Menu 3: Kuis dengan SQFlite.
/// Tidak ada login lagi: identitas diambil dari akun Firebase yang sudah login
/// di awal aplikasi, lalu disinkronkan otomatis ke database lokal SQLite.
class QuizModule extends StatefulWidget {
  const QuizModule({
    super.key,
    required this.uid,
    required this.email,
    this.displayName,
  });

  final String uid;
  final String email;
  final String? displayName;

  @override
  State<QuizModule> createState() => _QuizModuleState();
}

class _QuizModuleState extends State<QuizModule> {
  late final ThemeData _theme = AppTheme.light;
  late final Future<RegularUser> _future = _prepareUser();
  bool _adminMode = false;

  bool get _canAdmin => kAdminEmails.contains(widget.email.trim().toLowerCase());

  String get _fallbackName {
    final String? display = widget.displayName?.trim();
    if (display != null && display.length >= 3) return display;
    final String local = widget.email.split('@').first.trim();
    return local.length >= 3 ? local : '$local user';
  }

  Future<RegularUser> _prepareUser() async {
    final DatabaseService db = DatabaseService.instance;
    final String username = widget.email.trim().toLowerCase();
    final AppUser? found = await db.findUserByUsername(username);

    if (found is RegularUser) return found;
    if (found != null) {
      return RegularUser(
        id: found.id,
        name: found.name,
        username: found.username,
        passwordHash: found.passwordHash,
        createdAt: found.createdAt,
      );
    }

    final RegularUser user = RegularUser(
      name: _fallbackName,
      username: username,
      passwordHash: PasswordHasher.hash(widget.uid),
    );
    user.id = await db.insertUser(user);
    return user;
  }

  void _backToMenu() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _theme,
      child: FutureBuilder<RegularUser>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<RegularUser> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Scaffold(
              appBar: AppBar(leading: const BackToMenuButton()),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError || snapshot.data == null) {
            return Scaffold(
              appBar: AppBar(leading: const BackToMenuButton()),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Database lokal gagal dibuka.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }

          final RegularUser user = snapshot.data!;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _adminMode && _canAdmin
                ? AdminShell(
                    key: const ValueKey<String>('admin'),
                    user: AdminUser(
                      id: user.id,
                      name: user.name,
                      username: user.username,
                      passwordHash: user.passwordHash,
                      createdAt: user.createdAt,
                    ),
                    onLogout: _backToMenu,
                    onSwitchMode: () => setState(() => _adminMode = false),
                    switchLabel: 'Beralih ke Mode Peserta',
                  )
                : UserShell(
                    key: const ValueKey<String>('user'),
                    user: user,
                    onLogout: _backToMenu,
                    onSwitchMode:
                        _canAdmin ? () => setState(() => _adminMode = true) : null,
                    switchLabel: 'Beralih ke Mode Admin',
                  ),
          );
        },
      ),
    );
  }
}
