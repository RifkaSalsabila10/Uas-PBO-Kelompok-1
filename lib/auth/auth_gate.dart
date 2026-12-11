import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../firebase_crud/firebase_bootstrap.dart';
import '../menu/home_menu.dart';
import 'login_page.dart';

/// Gerbang login: belum login -> LoginPage, sudah login -> HomeMenuScreen.
/// Login cukup SEKALI; status tersimpan oleh Firebase.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Stream<User?>? _stream;
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    await FirebaseBootstrap.init();
    if (!mounted) return;
    setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!FirebaseBootstrap.ready) {
      return _FirebaseError(
        error: FirebaseBootstrap.error,
        retrying: _retrying,
        onRetry: _retry,
      );
    }

    _stream ??= FirebaseAuth.instance.authStateChanges();

    return StreamBuilder<User?>(
      stream: _stream,
      builder: (BuildContext context, AsyncSnapshot<User?> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final User? user = snapshot.data;
        if (user != null) return HomeMenuScreen(user: user);
        return const LoginPage();
      },
    );
  }
}

class _FirebaseError extends StatelessWidget {
  const _FirebaseError({
    required this.error,
    required this.retrying,
    required this.onRetry,
  });

  final String? error;
  final bool retrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.cloud_off_rounded, size: 72, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  'Tidak dapat terhubung ke Firebase',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pastikan android/app/google-services.json sudah ada '
                  'dan koneksi internet aktif.',
                  textAlign: TextAlign.center,
                ),
                if (error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    error!,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: retrying ? null : onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
