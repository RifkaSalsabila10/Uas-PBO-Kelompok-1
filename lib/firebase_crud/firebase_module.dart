import 'package:flutter/material.dart';

import 'home_screen.dart';

/// Menu 2: Firebase CRUD. Pengguna sudah login di awal aplikasi,
/// jadi langsung terhubung ke Firebase tanpa login ulang.
class FirebaseModule extends StatelessWidget {
  const FirebaseModule({super.key});

  static final ThemeData _theme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.amber,
      brightness: Brightness.light,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Theme(data: _theme, child: const HomeScreen());
  }
}
