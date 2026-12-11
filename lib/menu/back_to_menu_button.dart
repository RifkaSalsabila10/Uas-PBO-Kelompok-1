import 'package:flutter/material.dart';

/// Tombol panah kembali: menutup halaman modul dan kembali ke menu utama.
class BackToMenuButton extends StatelessWidget {
  const BackToMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Kembali ke menu',
      onPressed: () => Navigator.of(context).maybePop(),
    );
  }
}
