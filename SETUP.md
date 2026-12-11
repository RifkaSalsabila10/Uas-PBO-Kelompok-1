# UAS PBO - Kelompok 1 (2 TRPL B)
M. Amiril Mukminin Azzaky (1062546) & Rifka Salsabila (1062555)

## Alur aplikasi
1. Login (Firebase Auth) -> hanya SEKALI, status login tersimpan.
2. Home page dengan 3 button: Computer Vision, Firebase CRUD, SQFlite.
3. Tombol panah kembali di tiap menu -> kembali ke home page (tidak login ulang).
4. Logout ada di pojok kanan atas home page.

## Cara pasang
Salin isi zip ini (android/, assets/, lib/, pubspec.yaml) ke folder project, timpa file lama, lalu:
```
flutter clean
flutter pub get
flutter run
```

## Firebase (wajib)
- Authentication > Sign-in method > aktifkan Email/Password.
- Buat akun lewat Firebase console ATAU pakai tombol "Belum punya akun? Daftar" di aplikasi.
- Firestore Rules:
  ```
  rules_version = '2';
  service cloud.firestore {
    match /databases/{database}/documents {
      match /measurements/{doc} {
        allow read, write: if request.auth != null;
      }
    }
  }
  ```

## Menu SQFlite tanpa login kedua
Identitas diambil dari akun Firebase, lalu otomatis dibuatkan data lokal di SQLite.
- Akun yang emailnya ada di `kAdminEmails` (lib/app_config.dart, default test1@polman.com)
  bisa memakai MODE ADMIN (kelola soal, lihat pengguna) lewat tab Profil -> "Beralih ke Mode Admin".
- Akun lain otomatis menjadi peserta kuis.
- Tambahkan email anggota kelompok di `kAdminEmails` bila perlu.

## Perbaikan error
- "RIGHT OVERFLOWED BY 64 PIXELS" di form Tambah Pertanyaan: dropdown Kategori/Kesulitan
  sekarang tersusun vertikal dan memakai isExpanded.
