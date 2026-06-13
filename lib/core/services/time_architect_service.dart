import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter/foundation.dart';

import 'calendar_writer_service.dart';

/// Exception levée quand aucune donnée calendrier n'est disponible.
class NoCalendarDataException implements Exception {
  final String message;
  NoCalendarDataException([this.message = "Aucune donnée calendrier disponible."]);

  @override
  String toString() => message;
}

class TimeArchitectService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final CalendarWriterService _calendarService = CalendarWriterService();

  /// Récupère les données calendrier réelles avant d'envoyer à l'Architecte.
  /// 
  /// Retourne un map contenant:
  /// - `calendars`: Liste des calendriers avec piliers détectés
  /// - `busy_slots`: Créneaux occupés sur les 7 prochains jours
  Future<Map<String, dynamic>> _fetchRealCalendarData() async {
    try {
      // 1. Liste des calendriers avec détection de piliers
      final calendars = await _calendarService.listCalendarsWithPillars();

      if (calendars.isEmpty) {
        throw NoCalendarDataException();
      }

      // 2. Récupérer les créneaux occupés (7 jours)
      final busySlots = await _calendarService.getBusySlots(
        from: DateTime.now(),
        to: DateTime.now().add(const Duration(days: 7)),
      );

      // 3. Formater pour le payload
      final calendarList = calendars.map((c) => {
        'id': c.id,
        'name': c.name,
        'pillar': c.detectedPillar,
        'isPrimary': c.isPrimary,
        'needsConfirmation': c.needsConfirmation,
      }).toList();

      return {
        'calendars': calendarList,
        'busy_slots': busySlots,
      };
    } catch (e) {
      debugPrint('❌ Erreur fetch calendrier: $e');
      if (e is NoCalendarDataException) rethrow;
      throw NoCalendarDataException("Impossible d'accéder aux calendriers: $e");
    }
  }

  /// Envoie une requête à l'Architecte Temporel (Backend Gemini 2.5)
  /// 
  /// Injecte automatiquement les données calendrier réelles.
  Future<String> requestSchedule({
    required String blueprint,
    String calendarMapping = "Primary: Work, Secondary: Vitality",
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception("TimeArchitect: Utilisateur non connecté.");
    }

    try {
      // 1. Récupération de l'objet brut
      final dynamic tzData = await FlutterTimezone.getLocalTimezone();
      String raw = tzData.toString();
      debugPrint('🔍 RAW TIMEZONE: "$raw"');
      
      // 2. Extraction avec regex pour trouver le pattern Europe/Paris ou similaire
      String cleanTimezone = 'Europe/Paris'; // Fallback par défaut
      
      // Essayer d'extraire avec regex (cherche un pattern comme Europe/Paris, America/New_York, etc.)
      final RegExp tzRegex = RegExp(r'([A-Za-z]+/[A-Za-z_]+)');
      final match = tzRegex.firstMatch(raw);
      if (match != null) {
        cleanTimezone = match.group(1)!;
      } else if (raw.contains('(')) {
        // Fallback: extraction entre parenthèses
        String content = raw.split('(')[1];
        cleanTimezone = content.split(',')[0].replaceAll(')', '').trim();
      }
      
      // Validation finale: si ça ressemble pas à une timezone, on force le fallback
      if (!cleanTimezone.contains('/')) {
        debugPrint('⚠️ Timezone invalide détectée, forçage Europe/Paris');
        cleanTimezone = 'Europe/Paris';
      }

      debugPrint('🚀 TIMEZONE VERDICT FINAL: "$cleanTimezone"');

      // 2. Récupération RÉELLE des calendriers (nouveau!)
      final calendarData = await _fetchRealCalendarData();

      // DEBUG: Log détaillé pour diagnostiquer les hallucinations
      final calendars = calendarData['calendars'] as List<dynamic>;
      final busySlots = calendarData['busy_slots'] as List<dynamic>;
      debugPrint('📅 ========== CALENDRIERS RÉELS ==========');
      debugPrint('📅 Nombre de calendriers: ${calendars.length}');
      for (final cal in calendars) {
        debugPrint('📅 - ${cal['name']} (pillar: ${cal['pillar']}, isPrimary: ${cal['isPrimary']})');
      }
      debugPrint('📅 Nombre de créneaux occupés: ${busySlots.length}');
      debugPrint('📅 ==========================================');

      // 3. Création de la demande dans Firestore avec données réelles
      DocumentReference docRef = await _db
          .collection('users')
          .doc(user.uid)
          .collection('pending_actions')
          .add({
        'type': 'onboarding_blueprint',
        'status': 'PENDING',
        'createdAt': FieldValue.serverTimestamp(),
        'payload': {
          'blueprint': blueprint,
          'calendar_mapping': calendarMapping,
          'timezone': cleanTimezone,
          // Nouvelles données réelles
          'calendars': calendarData['calendars'],
          'busy_slots': calendarData['busy_slots'],
        },
      });

      debugPrint('🤖 Architecte contacté avec données réelles. ID: ${docRef.id}');
      return docRef.id;

    } on NoCalendarDataException {
      // Relancer pour que l'UI puisse afficher le message Uly
      rethrow;
    } catch (e) {
      debugPrint('❌ Erreur TimeArchitect: $e');
      rethrow;
    }
  }

  /// Écoute la réponse de l'IA en temps réel
  Stream<DocumentSnapshot> listenToMission(String missionId) {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    return _db
        .collection('users')
        .doc(user.uid)
        .collection('pending_actions')
        .doc(missionId)
        .snapshots();
  }
}