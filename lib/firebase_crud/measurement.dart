import 'package:cloud_firestore/cloud_firestore.dart';

class Measurement {
  const Measurement({
    this.id,
    required this.userId,
    required this.tanggal,
    required this.kwh,
    required this.tegangan,
    required this.arus,
    this.status = 'normal',
    required this.perangkat,
  });

  final String? id; // Document ID Firestore (null untuk data baru)
  final String userId; // UID Firebase Auth
  final DateTime tanggal;
  final double kwh;
  final double tegangan;
  final double arus;
  final String status; // 'normal', 'warning', 'error'
  final String perangkat;

  factory Measurement.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic>? data = doc.data();
    if (data == null) {
      throw Exception('Data document kosong');
    }
    final Object? rawTanggal = data['tanggal'];
    return Measurement(
      id: doc.id,
      userId: (data['userId'] as String?) ?? '',
      tanggal: rawTanggal is Timestamp ? rawTanggal.toDate() : DateTime.now(),
      kwh: (data['kwh'] as num?)?.toDouble() ?? 0.0,
      tegangan: (data['tegangan'] as num?)?.toDouble() ?? 0.0,
      arus: (data['arus'] as num?)?.toDouble() ?? 0.0,
      status: (data['status'] as String?) ?? 'normal',
      perangkat: (data['perangkat'] as String?) ?? 'Tidak diketahui',
    );
  }

  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'userId': userId,
      'tanggal': Timestamp.fromDate(tanggal),
      'kwh': kwh,
      'tegangan': tegangan,
      'arus': arus,
      'status': status,
      'perangkat': perangkat,
    };
  }

  Measurement copyWith({
    String? id,
    String? userId,
    DateTime? tanggal,
    double? kwh,
    double? tegangan,
    double? arus,
    String? status,
    String? perangkat,
  }) {
    return Measurement(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      tanggal: tanggal ?? this.tanggal,
      kwh: kwh ?? this.kwh,
      tegangan: tegangan ?? this.tegangan,
      arus: arus ?? this.arus,
      status: status ?? this.status,
      perangkat: perangkat ?? this.perangkat,
    );
  }

  @override
  String toString() =>
      'Measurement(id: $id, perangkat: $perangkat, kwh: $kwh, status: $status)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Measurement &&
        other.id == id &&
        other.userId == userId &&
        other.tanggal == tanggal &&
        other.kwh == kwh &&
        other.tegangan == tegangan &&
        other.arus == arus &&
        other.status == status &&
        other.perangkat == perangkat;
  }

  @override
  int get hashCode =>
      Object.hash(id, userId, tanggal, kwh, tegangan, arus, status, perangkat);
}
