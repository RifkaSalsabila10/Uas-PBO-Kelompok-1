import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'measurement.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String _collection = 'measurements';

  // CREATE
  Future<void> addMeasurement(Measurement measurement) async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) throw 'User tidak login';
    await _db.collection(_collection).add(measurement.toFirestore());
  }

  // READ (stream real-time, hanya data milik user yang login).
  // Pengurutan dilakukan di sisi aplikasi supaya TIDAK butuh composite index.
  Stream<List<Measurement>> getMeasurements() {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return Stream<List<Measurement>>.value(<Measurement>[]);

    return _db
        .collection(_collection)
        .where('userId', isEqualTo: user.uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
      final List<Measurement> list =
          snapshot.docs.map(Measurement.fromFirestore).toList();
      list.sort((Measurement a, Measurement b) => b.tanggal.compareTo(a.tanggal));
      return list;
    });
  }

  // UPDATE
  Future<void> updateMeasurement(String id, Measurement updated) async {
    await _db.collection(_collection).doc(id).update(updated.toFirestore());
  }

  // DELETE
  Future<void> deleteMeasurement(String id) async {
    await _db.collection(_collection).doc(id).delete();
  }
}
