import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:googleapis_auth/googleapis_auth.dart';
import 'package:http/http.dart' as http;

import 'auth_service.dart';

/// Mapping des piliers vers les couleurs Google Calendar.
/// Ref: https://developers.google.com/calendar/api/v3/reference/colors
class PillarColors {
  static const String accomplissement = '9';  // Blue
  static const String vitalite = '10';        // Green
  static const String exploration = '5';      // Yellow
  static const String introspection = '8';    // Graphite/Neutral

  /// Mots-clés pour auto-détection des piliers dans les noms de calendriers.
  static const Map<String, String> keywords = {
    // Vitalité
    'sport': 'vitalite',
    'gym': 'vitalite',
    'yoga': 'vitalite',
    'fitness': 'vitalite',
    'running': 'vitalite',
    'course': 'vitalite',
    'health': 'vitalite',
    'santé': 'vitalite',
    // Accomplissement  
    'work': 'accomplissement',
    'pro': 'accomplissement',
    'travail': 'accomplissement',
    'boulot': 'accomplissement',
    'business': 'accomplissement',
    'projet': 'accomplissement',
    // Exploration
    'culture': 'exploration',
    'perso': 'exploration',
    'hobby': 'exploration',
    'loisir': 'exploration',
    'voyage': 'exploration',
    'art': 'exploration',
  };

  /// Retourne le colorId pour un pilier donné.
  static String getColorId(String? pillar) {
    switch (pillar?.toLowerCase()) {
      case 'accomplissement':
        return accomplissement;
      case 'vitalite':
      case 'vitalité':
        return vitalite;
      case 'exploration':
        return exploration;
      case 'introspection':
        return introspection;
      default:
        return '9'; // Blue par défaut
    }
  }

  /// Détecte le pilier à partir du nom d'un calendrier.
  static String? detectPillarFromName(String calendarName) {
    final lowerName = calendarName.toLowerCase();
    for (final entry in keywords.entries) {
      if (lowerName.contains(entry.key)) {
        return entry.value;
      }
    }
    return null; // Inconnu, nécessite confirmation utilisateur
  }
}

/// Service "Maçon" - Gère le calendrier centralisé avec piliers et couleurs.
class CalendarWriterService {
  static const List<String> _scopes = [
    'https://www.googleapis.com/auth/calendar',
    'https://www.googleapis.com/auth/calendar.events',
  ];

  calendar.CalendarApi? _calendarApi;
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: _scopes);

  /// Initialise l'API Calendar avec authentification.
  ///
  /// Uses signInSilently() — NEVER triggers a UI popup.
  /// If the user isn't authenticated, returns false gracefully.
  Future<bool> _initCalendarApi() async {
    try {
      if (_calendarApi != null) {
        return true;
      }

      if (kIsWeb) {
        final token = AuthService.webAccessToken;
        if (token == null || token.isEmpty) {
          debugPrint('⚠️ CalendarWriter: Token OAuth web manquant.');
          return false;
        }

        final accessToken = AccessToken(
          'Bearer',
          token,
          DateTime.now().toUtc().add(const Duration(minutes: 50)),
        );
        final credentials = AccessCredentials(accessToken, null, _scopes);
        final authClient = authenticatedClient(http.Client(), credentials);
        _calendarApi = calendar.CalendarApi(authClient);
        return true;
      }

      // STRICTLY use signInSilently — no UI popup allowed
      GoogleSignInAccount? account = _googleSignIn.currentUser;
      account ??= await _googleSignIn.signInSilently();

      if (account == null) {
        debugPrint('⚠️ CalendarWriter: No silent auth — skipping calendar');
        return false;
      }

      final httpClient = await _googleSignIn.authenticatedClient();
      if (httpClient == null) return false;

      _calendarApi = calendar.CalendarApi(httpClient);
      return true;
    } catch (e) {
      debugPrint('❌ CalendarWriter init error: $e');
      return false;
    }
  }

  /// Applique le plan JSON de l'Architecte au calendrier.
  /// 
  /// Format attendu:
  /// ```json
  /// {
  ///   "actions": [
  ///     {
  ///       "title": "Course",
  ///       "start": "2026-02-10T07:00:00",
  ///       "end": "2026-02-10T08:00:00",
  ///       "pillar": "vitalite",
  ///       "description": "5km"
  ///     }
  ///   ],
  ///   "introspection_time": "19:00"
  /// }
  /// ```
  Future<CalendarWriteResult> applyPlanToCalendar(Map<String, dynamic> plan) async {
    final List<String> successEvents = [];
    final List<String> failedEvents = [];
    final List<String> updatedEvents = [];

    try {
      if (!await _initCalendarApi()) {
        return CalendarWriteResult(
          success: false,
          message: "Authentification Google échouée.",
          eventsCreated: 0,
        );
      }

      final List<dynamic> actions = plan['actions'] ?? [];

      for (final action in actions) {
        try {
          final result = await _processAction(action as Map<String, dynamic>);
          if (result == _ActionResult.created) {
            successEvents.add(action['title'] ?? 'Événement');
          } else if (result == _ActionResult.updated) {
            updatedEvents.add(action['title'] ?? 'Événement');
          }
        } catch (e) {
          failedEvents.add(action['title'] ?? 'Événement');
          debugPrint('❌ Échec: ${action['title']} - $e');
        }
      }

      // Ajouter l'introspection hebdomadaire si spécifiée
      final introspectionTime = plan['introspection_time'] as String?;
      if (introspectionTime != null) {
        await _ensureWeeklyIntrospection(introspectionTime);
      }

      return CalendarWriteResult(
        success: failedEvents.isEmpty,
        message: "Créés: ${successEvents.length}, Mis à jour: ${updatedEvents.length}, Échecs: ${failedEvents.length}",
        eventsCreated: successEvents.length,
        eventsUpdated: updatedEvents.length,
        successEvents: successEvents,
        failedEvents: failedEvents,
      );

    } catch (e) {
      debugPrint('❌ Erreur CalendarWriter: $e');
      return CalendarWriteResult(
        success: false,
        message: "Erreur: $e",
        eventsCreated: 0,
      );
    }
  }

  /// Traite une action : création ou mise à jour.
  Future<_ActionResult> _processAction(Map<String, dynamic> action) async {
    final String title = action['title'] ?? 'Événement Itha';
    final String startIso = action['start'] ?? '';
    final String endIso = action['end'] ?? '';
    final String? pillar = action['pillar'];
    final String colorId = PillarColors.getColorId(pillar);

    final DateTime startTime = DateTime.parse(startIso);
    final DateTime endTime = DateTime.parse(endIso);

    // Vérifier si un événement similaire existe déjà
    final existingEvent = await _findExistingEvent(title, startTime, endTime);

    if (existingEvent != null) {
      // Mise à jour de la couleur seulement
      existingEvent.colorId = colorId;
      await _calendarApi!.events.update(existingEvent, 'primary', existingEvent.id!);
      debugPrint('🔄 Couleur mise à jour: $title → $pillar');
      return _ActionResult.updated;
    }

    // Créer un nouvel événement
    final event = calendar.Event(
      summary: title,
      description: action['description'] ?? '',
      colorId: colorId,
      start: calendar.EventDateTime(
        dateTime: startTime,
        timeZone: 'Europe/Paris',
      ),
      end: calendar.EventDateTime(
        dateTime: endTime,
        timeZone: 'Europe/Paris',
      ),
    );

    await _calendarApi!.events.insert(event, 'primary');
    debugPrint('✅ Événement créé: $title ($pillar)');
    return _ActionResult.created;
  }

  /// Recherche un événement existant par titre et créneau horaire.
  Future<calendar.Event?> _findExistingEvent(
    String title,
    DateTime start,
    DateTime end,
  ) async {
    try {
      // Recherche dans une fenêtre de ±30 minutes
      final searchStart = start.subtract(const Duration(minutes: 30));
      final searchEnd = end.add(const Duration(minutes: 30));

      final events = await _calendarApi!.events.list(
        'primary',
        timeMin: searchStart.toUtc(),
        timeMax: searchEnd.toUtc(),
        q: title,
        singleEvents: true,
      );

      for (final event in events.items ?? []) {
        if (event.summary?.toLowerCase() == title.toLowerCase()) {
          return event;
        }
      }
    } catch (e) {
      debugPrint('⚠️ Erreur recherche événement: $e');
    }
    return null;
  }

  /// Liste tous les calendriers et détecte les piliers associés.
  Future<List<CalendarInfo>> listCalendarsWithPillars() async {
    if (!await _initCalendarApi()) return [];

    final result = <CalendarInfo>[];

    try {
      final calendarList = await _calendarApi!.calendarList.list();

      for (final cal in calendarList.items ?? []) {
        final name = cal.summary ?? 'Sans nom';
        final pillar = PillarColors.detectPillarFromName(name);

        result.add(CalendarInfo(
          id: cal.id ?? '',
          name: name,
          detectedPillar: pillar,
          isPrimary: cal.primary ?? false,
        ));
      }
    } catch (e) {
      debugPrint('❌ Erreur listage calendriers: $e');
    }

    return result;
  }

  /// Copie les événements d'un calendrier secondaire vers Primary avec couleur pilier.
  Future<int> reportSecondaryCalendar(
    String sourceCalendarId,
    String pillar,
    DateTime from,
    DateTime to,
  ) async {
    if (!await _initCalendarApi()) return 0;

    int copiedCount = 0;
    final colorId = PillarColors.getColorId(pillar);

    try {
      final events = await _calendarApi!.events.list(
        sourceCalendarId,
        timeMin: from.toUtc(),
        timeMax: to.toUtc(),
        singleEvents: true,
      );

      for (final event in events.items ?? []) {
        // Vérifier si déjà dans Primary
        final existing = await _findExistingEvent(
          event.summary ?? '',
          event.start?.dateTime ?? DateTime.now(),
          event.end?.dateTime ?? DateTime.now(),
        );

        if (existing != null) {
          // Mise à jour couleur
          existing.colorId = colorId;
          await _calendarApi!.events.update(existing, 'primary', existing.id!);
        } else {
          // Copie avec nouvelle couleur
          final copy = calendar.Event(
            summary: event.summary,
            description: event.description,
            colorId: colorId,
            start: event.start,
            end: event.end,
          );
          await _calendarApi!.events.insert(copy, 'primary');
        }
        copiedCount++;
      }
    } catch (e) {
      debugPrint('❌ Erreur reporting: $e');
    }

    return copiedCount;
  }

  /// Assure la présence du "Bilan Hebdomadaire" chaque dimanche.
  Future<void> _ensureWeeklyIntrospection(String timeStr) async {
    // Calculer le prochain dimanche
    final now = DateTime.now();
    final daysUntilSunday = (DateTime.sunday - now.weekday) % 7;
    final nextSunday = now.add(Duration(days: daysUntilSunday == 0 ? 7 : daysUntilSunday));

    // Parser l'heure (format "HH:mm")
    final parts = timeStr.split(':');
    final hour = int.tryParse(parts[0]) ?? 19;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;

    final startTime = DateTime(nextSunday.year, nextSunday.month, nextSunday.day, hour, minute);
    final endTime = startTime.add(const Duration(minutes: 15));

    // Vérifier si déjà existant
    final existing = await _findExistingEvent('Bilan Hebdomadaire', startTime, endTime);
    if (existing != null) {
      debugPrint('ℹ️ Bilan Hebdomadaire déjà présent');
      return;
    }

    // Créer l'événement
    final event = calendar.Event(
      summary: 'Bilan Hebdomadaire',
      description: 'Session d\'introspection avec Uly - 15 minutes pour faire le point sur ta semaine.',
      colorId: PillarColors.introspection,
      start: calendar.EventDateTime(
        dateTime: startTime,
        timeZone: 'Europe/Paris',
      ),
      end: calendar.EventDateTime(
        dateTime: endTime,
        timeZone: 'Europe/Paris',
      ),
    );

    await _calendarApi!.events.insert(event, 'primary');
    debugPrint('✅ Bilan Hebdomadaire créé pour ${startTime.toString()}');
  }

  /// Récupère les créneaux occupés sur tous les calendriers.
  /// 
  /// Retourne une liste de maps avec start, end, calendarName, summary.
  Future<List<Map<String, dynamic>>> getBusySlots({
    required DateTime from,
    required DateTime to,
  }) async {
    if (!await _initCalendarApi()) return [];

    final List<Map<String, dynamic>> busySlots = [];

    try {
      // Lister tous les calendriers
      final calendarList = await _calendarApi!.calendarList.list();

      for (final cal in calendarList.items ?? []) {
        final calId = cal.id;
        final calName = cal.summary ?? 'Sans nom';

        if (calId == null) continue;

        try {
          // Récupérer les événements de ce calendrier
          final events = await _calendarApi!.events.list(
            calId,
            timeMin: from.toUtc(),
            timeMax: to.toUtc(),
            singleEvents: true,
            orderBy: 'startTime',
          );

          for (final event in events.items ?? []) {
            final startDt = event.start?.dateTime ?? event.start?.date;
            final endDt = event.end?.dateTime ?? event.end?.date;

            if (startDt != null && endDt != null) {
              busySlots.add({
                'start': startDt.toIso8601String(),
                'end': endDt.toIso8601String(),
                'calendar': calName,
                'summary': event.summary ?? 'Occupé',
              });
            }
          }
        } catch (e) {
          debugPrint('⚠️ Erreur lecture calendrier $calName: $e');
        }
      }
    } catch (e) {
      debugPrint('❌ Erreur getBusySlots: $e');
    }

    debugPrint('📅 ${busySlots.length} créneaux occupés trouvés');
    return busySlots;
  }
}

enum _ActionResult { created, updated }

/// Informations sur un calendrier détecté.
class CalendarInfo {
  final String id;
  final String name;
  final String? detectedPillar;
  final bool isPrimary;

  CalendarInfo({
    required this.id,
    required this.name,
    this.detectedPillar,
    this.isPrimary = false,
  });

  /// Vrai si le calendrier nécessite confirmation utilisateur pour le pilier.
  bool get needsConfirmation => !isPrimary && detectedPillar == null;
}

/// Résultat de l'opération d'écriture calendrier.
class CalendarWriteResult {
  final bool success;
  final String message;
  final int eventsCreated;
  final int eventsUpdated;
  final List<String> successEvents;
  final List<String> failedEvents;

  CalendarWriteResult({
    required this.success,
    required this.message,
    required this.eventsCreated,
    this.eventsUpdated = 0,
    this.successEvents = const [],
    this.failedEvents = const [],
  });
}