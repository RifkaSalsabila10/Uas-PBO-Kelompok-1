import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_config.dart';
import '../cv/cv_screen.dart';
import '../firebase_crud/auth_service.dart';
import '../firebase_crud/firebase_module.dart';
import '../quiz/quiz_module.dart';

const Color _kIndigo = Color(0xFF3F51B5);
const Color _kOrange = Color(0xFFF57C00);
const Color _kTeal = Color(0xFF00796B);
const Color _kBackground = Color(0xFFF4F5FB);

/// Home page: tampil setelah login. Berisi 3 button menu (warna solid).
class HomeMenuScreen extends StatelessWidget {
  const HomeMenuScreen({super.key, required this.user});

  final User user;

  String get _displayName {
    final String? name = user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final String email = user.email ?? 'Pengguna';
    return email.split('@').first;
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext _) => page),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda akan keluar dari akun dan harus login lagi.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await AuthService().signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String initial =
        _displayName.isEmpty ? '?' : _displayName.substring(0, 1).toUpperCase();

    return Scaffold(
      backgroundColor: _kBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // ============ INFO PENGGUNA (tanpa header) ============
                  Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: _kIndigo,
                        child: Text(
                          initial,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Halo, $_displayName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              user.email ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Keluar akun',
                        onPressed: () => _logout(context),
                        icon: const Icon(Icons.logout_rounded, color: _kIndigo),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // ============ MENU ============
                  const Text(
                    'Menu Utama',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'UAS PBO • $kGroupName • $kClassName',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 18),
                  _AnimatedEntry(
                    index: 0,
                    child: _MenuCard(
                      icon: Icons.center_focus_strong_rounded,
                      title: 'Computer Vision',
                      subtitle: 'Deteksi bahasa isyarat dengan YOLOv11 (TFLite)',
                      color: _kIndigo,
                      onTap: () => _open(context, const CvScreen()),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _AnimatedEntry(
                    index: 1,
                    child: _MenuCard(
                      icon: Icons.bolt_rounded,
                      title: 'Firebase CRUD',
                      subtitle: 'Monitoring listrik: tambah, ubah, hapus data (Firestore)',
                      color: _kOrange,
                      onTap: () => _open(context, const FirebaseModule()),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _AnimatedEntry(
                    index: 2,
                    child: _MenuCard(
                      icon: Icons.quiz_rounded,
                      title: 'SQFlite',
                      subtitle: 'Aplikasi kuis dengan database lokal SQLite',
                      color: _kTeal,
                      onTap: () => _open(
                        context,
                        QuizModule(
                          uid: user.uid,
                          email: user.email ?? user.uid,
                          displayName: user.displayName,
                        ),
                      ),
                    ),
                  ),

                  // ============ ANGGOTA ============
                  const SizedBox(height: 24),
                  Card(
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Icon(Icons.groups_rounded, color: _kIndigo),
                              const SizedBox(width: 8),
                              Text(
                                'Anggota $kGroupName',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final GroupMember m in kGroupMembers)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              leading: CircleAvatar(
                                backgroundColor: const Color(0xFFE8EAF6),
                                child: Text(
                                  m.name.substring(0, 1),
                                  style: const TextStyle(
                                    color: _kIndigo,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              title: Text(
                                m.name,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text('NIM ${m.nim} • $kClassName'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Animasi muncul (fade + geser naik) untuk tiap kartu menu.
class _AnimatedEntry extends StatelessWidget {
  const _AnimatedEntry({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + index * 180),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 28 * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
