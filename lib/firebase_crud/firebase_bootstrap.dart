import 'package:firebase_core/firebase_core.dart';

/// Inisialisasi Firebase yang aman: kalau gagal, aplikasi tetap jalan
/// dan modul Firebase menampilkan pesan error (bukan crash).
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool ready = false;
  static String? error;

  static Future<void> init() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      ready = true;
      error = null;
    } catch (e) {
      ready = false;
      error = e.toString();
    }
  }
}
