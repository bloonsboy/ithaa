import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/models.dart';

/// Represents a score for a sub-pillar category
class SubPillarScore {
  final String id;
  final String name;
  final String meaning;
  final double points;
  final double maxPoints;

  const SubPillarScore({
    required this.id,
    required this.name,
    required this.meaning,
    required this.points,
    required this.maxPoints,
  });

  double get percentage => (points / maxPoints * 100).clamp(0.0, 100.0);
}

/// Represents all scores for a pillar in a given month
class PillarMonthScore {
  final Pillar pillar;
  final List<SubPillarScore> subcategories;

  PillarMonthScore({
    required this.pillar,
    required this.subcategories,
  });

  double get totalPoints => subcategories.fold(0.0, (total, sub) => total + sub.points);
  
  double get averagePercentage {
    if (subcategories.isEmpty) return 0.0;
    final avg = subcategories.fold(0.0, (total, sub) => total + sub.percentage) / subcategories.length;
    return avg.clamp(0.0, 100.0);
  }
}

class ScoresService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _scoresRef {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid).collection('scores');
  }

  /// Format month key as YYYY-MM
  String _monthKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}';
  }

  /// Watches scores for a given month
  Stream<Map<Pillar, PillarMonthScore>> watchMonthScores(DateTime date) {
    final ref = _scoresRef;
    if (ref == null) {
      return Stream.value({});
    }

    final monthKey = _monthKey(date);

    return ref.doc(monthKey).snapshots().map((snapshot) {
      if (!snapshot.exists) return {};

      final data = snapshot.data() ?? {};
      final result = <Pillar, PillarMonthScore>{};

      for (final pillar in Pillar.values) {
        final pillarData = data[pillar.name] as Map<String, dynamic>?;
        if (pillarData != null) {
          final subcategories = _parseSubcategoriesFromFirestore(pillarData);
          result[pillar] = PillarMonthScore(
            pillar: pillar,
            subcategories: subcategories,
          );
        }
      }

      return result;
    });
  }

  /// Parse subcategories from Firestore data
  List<SubPillarScore> _parseSubcategoriesFromFirestore(
    Map<String, dynamic> data,
  ) {
    final subcats = data['subcategories'] as List<dynamic>? ?? [];
    return subcats
        .whereType<Map<String, dynamic>>()
        .map((sub) => SubPillarScore(
              id: sub['id'] as String? ?? '',
              name: sub['name'] as String? ?? '',
              meaning: sub['meaning'] as String? ?? '',
              points: (sub['points'] as num?)?.toDouble() ?? 0.0,
              maxPoints: (sub['maxPoints'] as num?)?.toDouble() ?? 100.0,
            ))
        .toList();
  }

  /// Update scores for a specific pillar in a month
  /// Structure: scores/{year-month}/{pillar}/subcategories
  Future<void> updatePillarScores({
    required DateTime month,
    required Pillar pillar,
    required List<SubPillarScore> subcategories,
  }) async {
    final ref = _scoresRef;
    if (ref == null) return;

    final monthKey = _monthKey(month);
    final subcatsData = subcategories
        .map((sub) => {
              'id': sub.id,
              'name': sub.name,
              'meaning': sub.meaning,
              'points': sub.points,
              'maxPoints': sub.maxPoints,
            })
        .toList();

    await ref.doc(monthKey).set({
      pillar.name: {
        'subcategories': subcatsData,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
  }

  /// Reads doc `2026-02`, subtracts 10 from every subcategory points
  /// (clamped ≥ 0), and writes the result to doc `2026-01`.
  Future<void> generateJanuaryMockData() async {
    final ref = _scoresRef;
    if (ref == null) return;

    final snapshot = await ref.doc('2026-02').get();
    if (!snapshot.exists) return;

    final data = snapshot.data() ?? {};
    final cloned = <String, dynamic>{};

    for (final pillar in Pillar.values) {
      final pillarData = data[pillar.name] as Map<String, dynamic>?;
      if (pillarData == null) continue;

      final subcats = pillarData['subcategories'] as List<dynamic>? ?? [];
      final modifiedSubcats = subcats
          .whereType<Map<String, dynamic>>()
          .map((sub) {
        final points = (sub['points'] as num?)?.toDouble() ?? 0.0;
        return <String, dynamic>{
          ...sub,
          'points': (points - 10).clamp(0.0, double.infinity),
        };
      }).toList();

      cloned[pillar.name] = {
        'subcategories': modifiedSubcats,
        'updatedAt': FieldValue.serverTimestamp(),
      };
    }

    await ref.doc('2026-01').set(cloned);
  }

  /// Returns all available month document IDs (e.g. ['2026-01', '2026-02']).
  Future<List<String>> listAvailableMonths() async {
    final ref = _scoresRef;
    if (ref == null) return [];

    final snapshot = await ref.orderBy(FieldPath.documentId).get();
    return snapshot.docs.map((doc) => doc.id).toList();
  }
}
