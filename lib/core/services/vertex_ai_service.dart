import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../config/uly_constants.dart';
import 'prompt_config_service.dart';
import 'calendar_writer_service.dart';

/// Structure des scores d'évaluation initiale
class InitialAssessment {
  final Map<String, dynamic> accomplishment;
  final Map<String, dynamic> vitality;
  final Map<String, dynamic> exploration;

  InitialAssessment({
    required this.accomplishment,
    required this.vitality,
    required this.exploration,
  });

  /// Retourne les données pour Firestore (structure plate pour sauvegarde directe)
  Map<String, dynamic> toFirestoreData() => {
    'createdAt': FieldValue.serverTimestamp(),
  };

  /// Retourne la structure des piliers (accomplishment, vitality, exploration)
  Map<String, Map<String, dynamic>> getPillarScores() => {
    'accomplishment': accomplishment,
    'vitality': vitality,
    'exploration': exploration,
  };

  factory InitialAssessment.fromJson(Map<String, dynamic> json) {
    return InitialAssessment(
      accomplishment: json['accomplishment'] as Map<String, dynamic>? ?? {},
      vitality: json['vitality'] as Map<String, dynamic>? ?? {},
      exploration: json['exploration'] as Map<String, dynamic>? ?? {},
    );
  }
}

/// Représente une quête
class Quest {
  final String title;
  final String targetPillar;
  final String targetSubPillar;
  final String difficultyTier;
  final int difficulty; // 1-5: difficulté de la quest
  final bool consistencyCritical;
  final String frequency;
  final int occurrencesPerWeek;
  final List<String> checklist;

  Quest({
    required this.title,
    required this.targetPillar,
    required this.targetSubPillar,
    required this.difficultyTier,
    required this.difficulty,
    required this.consistencyCritical,
    required this.frequency,
    required this.occurrencesPerWeek,
    required this.checklist,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    'target_pillar': targetPillar,
    'target_sub_pillar': targetSubPillar,
    'difficulty_tier': difficultyTier,
    'difficulty': difficulty,
    'consistency_critical': consistencyCritical,
    'frequency': frequency,
    'occurrences_per_week': occurrencesPerWeek,
    'checklist': checklist,
  };

  factory Quest.fromJson(Map<String, dynamic> json) {
    return Quest(
      title: json['title'] as String? ?? '',
      targetPillar: json['target_pillar'] as String? ?? '',
      targetSubPillar: json['target_sub_pillar'] as String? ?? '',
      difficultyTier: json['difficulty_tier'] as String? ?? '',
      difficulty: _convertBaseXpToDifficulty(json['base_xp'] as int? ?? 30),
      consistencyCritical: json['consistency_critical'] as bool? ?? false,
      frequency: json['frequency'] as String? ?? '',
      occurrencesPerWeek: json['occurrences_per_week'] as int? ?? 0,
      checklist: List<String>.from(json['checklist'] as List? ?? []),
    );
  }

  /// Convertit une valeur de base_xp (10-50) en difficulty (1-5)
  /// Formule linéaire: difficulty = 1 + (baseXp - 10) / 10
  /// Exemples: 10 → 1, 30 → 3, 50 → 5
  static int _convertBaseXpToDifficulty(int baseXp) {
    final difficulty = 1 + (baseXp - 10) ~/ 10;
    return difficulty.clamp(1, 5);
  }
}

/// Représente une action calendaire
class CalendarAction {
  final String action;
  final String title;
  final String? description;
  final String? startTime;
  final String? endTime;
  final int? durationMinutes;
  final List<String> days;
  final String? colorId;
  final String? pillar; // 'accomplissement', 'vitalite', ou 'exploration'
  final String? linkedQuestId; // Lien vers la quest correspondante

  CalendarAction({
    required this.action,
    required this.title,
    this.description,
    this.startTime,
    this.endTime,
    this.durationMinutes,
    required this.days,
    this.colorId,
    this.pillar,
    this.linkedQuestId,
  });

  Map<String, dynamic> toJson() => {
    'action': action,
    'title': title,
    if (description != null) 'description': description,
    if (startTime != null) 'start_time': startTime,
    if (endTime != null) 'end_time': endTime,
    if (durationMinutes != null) 'duration_minutes': durationMinutes,
    'days': days,
    if (colorId != null) 'color_id': colorId,
    if (pillar != null) 'pillar': pillar,
    if (linkedQuestId != null) 'linked_quest_id': linkedQuestId,
  };

  factory CalendarAction.fromJson(Map<String, dynamic> json) {
    final colorId = json['color_id'] as String?;
    final pillarFromColor = _pillarFromColor(colorId);
    
    return CalendarAction(
      action: json['action'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      startTime: json['start_time'] as String?,
      endTime: json['end_time'] as String?,
      durationMinutes: json['duration_minutes'] as int?,
      days: List<String>.from(json['days'] as List? ?? []),
      colorId: colorId,
      pillar: json['pillar'] as String? ?? pillarFromColor,
      linkedQuestId: json['linked_quest_id'] as String?,
    );
  }

  /// Convertit une couleur (colorId) en nom de pilier
  static String? _pillarFromColor(String? colorId) {
    switch (colorId?.toLowerCase()) {
      case 'blue':
        return 'accomplissement';
      case 'green':
        return 'vitalite';
      case 'yellow':
        return 'exploration';
      case 'orange':
        return 'vitalite';
      case 'graphite':
        return 'introspection';
      default:
        return null;
    }
  }
}

/// Graines de découverte pour explorer de nouveaux intérêts
class DiscoverySeed {
  final List<String> accomplishmentTopics;
  final List<String> vitalityPreferences;
  final List<String> explorationInterests;
  final Map<String, dynamic> locationContext;

  DiscoverySeed({
    required this.accomplishmentTopics,
    required this.vitalityPreferences,
    required this.explorationInterests,
    required this.locationContext,
  });

  /// Retourne la structure plate pour Firestore
  Map<String, dynamic> toJson() => {
    'accomplishment_topics': accomplishmentTopics,
    'vitality_preferences': vitalityPreferences,
    'exploration_interests': explorationInterests,
    'location_context': locationContext,
    'createdAt': FieldValue.serverTimestamp(),
  };

  factory DiscoverySeed.fromJson(Map<String, dynamic> json) {
    return DiscoverySeed(
      accomplishmentTopics: List<String>.from(json['accomplishment_topics'] as List? ?? []),
      vitalityPreferences: List<String>.from(json['vitality_preferences'] as List? ?? []),
      explorationInterests: List<String>.from(json['exploration_interests'] as List? ?? []),
      locationContext: json['location_context'] as Map<String, dynamic>? ?? {},
    );
  }
}

/// Message de chat pour la session d'onboarding
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}

/// Profil extrait de la conversation d'onboarding.
class OnboardingProfile {
  final String accomplishment;
  final String vitality;
  final String exploration;

  const OnboardingProfile({
    required this.accomplishment,
    required this.vitality,
    required this.exploration,
  });

  Map<String, dynamic> toJson() => {
        'accomplishment': accomplishment,
        'vitality': vitality,
        'exploration': exploration,
        'createdAt': FieldValue.serverTimestamp(),
      };

  factory OnboardingProfile.fromJson(Map<String, dynamic> json) {
    return OnboardingProfile(
      accomplishment: json['accomplishment'] as String? ?? '',
      vitality: json['vitality'] as String? ?? '',
      exploration: json['exploration'] as String? ?? '',
    );
  }
}

/// Service pour interagir avec Vertex AI (Gemini 2.5) pour l'onboarding.
///
/// Ce service gère :
/// - L'initialisation du modèle Gemini avec prompt dynamique depuis Firestore
/// - La session de chat avec contexte
/// - L'extraction du profil JSON
/// - La sauvegarde dans Firestore
class VertexAIService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final PromptConfigService _promptConfigService = PromptConfigService();

  GenerativeModel? _model;
  ChatSession? _chatSession;
  SupportedLanguage _currentLanguage = SupportedLanguage.fr;

  final List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _isProfileComplete = false;
  bool get isProfileComplete => _isProfileComplete;

  OnboardingProfile? _extractedProfile;
  OnboardingProfile? get extractedProfile => _extractedProfile;

  // Structures d'onboarding complet
  InitialAssessment? _assessment;
  List<Quest> _quests = [];
  List<CalendarAction> _actions = [];
  DiscoverySeed? _seeds;

  SupportedLanguage get currentLanguage => _currentLanguage;

  // Éviter les boucles de payloads
  int _payloadCheckCount = 0;


  /// Initialise le modèle Gemini avec le prompt dynamique depuis Firestore.
  /// 
  /// Flux unifié:
  /// 1. Récupère prompt et greeting depuis Firestore
  /// 2. Injecte le prénom utilisateur dans les deux
  /// 3. Passe le prompt au modèle comme systemInstruction
  /// 4. Envoie le greeting comme message invisible à Gemini
  /// 5. Gemini génère UNE réponse complète (bienvenue + piliers + question)
  Future<void> initialize(SupportedLanguage language) async {
    _currentLanguage = language;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Fetch dynamic texts from Firestore
      final rawPrompt = await _promptConfigService.fetchUlyPrompt(language);
      final rawGreeting = await _promptConfigService.fetchUlyGreeting(language);

      // Extract user's first name for personalization
      final user = _auth.currentUser;
      final userFirstName = _extractFirstName(user?.displayName);

      // Inject name into both texts
      final personalizedPrompt = _injectUserName(rawPrompt, userFirstName);
      final personalizedGreeting = _injectUserName(rawGreeting, userFirstName);

      debugPrint('VertexAIService: Prompt (${personalizedPrompt.length} chars) for "$userFirstName"');

      // Initialize model with personalized systemInstruction
      _model = FirebaseAI.googleAI().generativeModel(
        model: kUlyModelId,
        systemInstruction: Content.system(personalizedPrompt),
      );

      // Start chat session
      _chatSession = _model!.startChat();

      // Clear messages (no pre-display of greeting)
      _messages.clear();
      notifyListeners();

      // Send greeting as invisible trigger → Gemini generates unified response
      await _generateUnifiedWelcome(language, personalizedGreeting);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Erreur d\'initialisation : $e';
      _isLoading = false;
      notifyListeners();
      debugPrint('VertexAIService.initialize error: $e');
    }
  }

  /// Génère une réponse unifiée de bienvenue.
  /// 
  /// Envoie le greeting comme contexte invisible pour que Gemini
  /// produise une seule réponse fluide incluant:
  /// - Le message de bienvenue personnalisé
  /// - L'explication des 3 piliers
  /// - La question ouverte
  Future<void> _generateUnifiedWelcome(SupportedLanguage language, String greeting) async {
    if (_chatSession == null) return;

    try {
      // Message invisible qui inclut le greeting comme contexte
      final trigger = language == SupportedLanguage.fr
          ? '''Voici le message d'accueil préparé pour l'utilisateur:
"$greeting"

Intègre ce message d'accueil et déroule la Phase 1 : présente-toi brièvement comme Uly, explique les 3 piliers (Accomplissement, Vitalité, Exploration) et termine par la question ouverte sur le parcours de l'utilisateur. Génère une seule réponse fluide et cohérente.'''
          : '''Here is the prepared welcome message for the user:
"$greeting"

Integrate this welcome message and proceed with Phase 1: briefly introduce yourself as Uly, explain the 3 pillars (Accomplishment, Vitality, Exploration) and end with the open question about the user's journey. Generate a single fluid and coherent response.''';

      final response = await _chatSession!.sendMessage(Content.text(trigger));
      final responseText = response.text ?? '';

      if (responseText.isNotEmpty) {
        _messages.add(ChatMessage(
          text: responseText,
          isUser: false,
          timestamp: DateTime.now(),
        ));
        debugPrint('VertexAIService: Unified welcome generated (${responseText.length} chars)');
      }
    } catch (e) {
      debugPrint('VertexAIService._generateUnifiedWelcome error: $e');
    }
  }

  /// Injecte le prénom utilisateur dans un texte.
  /// 
  /// Remplace toutes les variantes de placeholders :
  /// [Prénom], [Name], [prénom], [name]
  String _injectUserName(String text, String firstName) {
    return text
        .replaceAll('[Prénom]', firstName)
        .replaceAll('[Name]', firstName)
        .replaceAll('[prénom]', firstName)
        .replaceAll('[name]', firstName);
  }

  /// Extrait le prénom du displayName (premier mot).
  String _extractFirstName(String? displayName) {
    if (displayName == null || displayName.isEmpty) {
      return 'Voyageur';
    }
    return displayName.trim().split(' ').first;
  }

  Future<String> _sendToModel(String message) async {
    if (_chatSession != null) {
      try {
        final response = await _chatSession!.sendMessage(Content.text(message));
        return response.text ?? '';
      } catch (e) {
        if (!e.toString().contains('Unhandled format for Content')) {
          rethrow;
        }
        debugPrint('⚠️ VertexAIService: ChatSession failed, fallback to generateContent.');
      }
    }

    if (_model == null) return '';
    final response = await _model!.generateContent([Content.text(message)]);
    return response.text ?? '';
  }

  /// Envoie un message à Uly et attend sa réponse.
  /// 
  /// Injecte le contexte calendrier réel et la langue utilisateur avant chaque message.
  /// [userLangCode] est le code locale détecté par le STT (ex: 'fr-FR', 'en-US').
  /// Si null, aucune instruction de langue n'est ajoutée.
  Future<void> sendMessage(String userMessage, {String? userLangCode}) async {
    if (_chatSession == null || userMessage.trim().isEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    // Ajouter le message utilisateur (affichage UI)
    _messages.add(ChatMessage(
      text: userMessage,
      isUser: true,
      timestamp: DateTime.now(),
    ));
    notifyListeners();

    try {
      // 1. Récupérer les données calendrier RÉELLES
      Map<String, dynamic> calendarData = {
        'calendars': [],
        'busy_slots': [],
      };

      try {
        final calendarService = CalendarWriterService();
        final calendars = await calendarService.listCalendarsWithPillars();
        final busySlots = await calendarService.getBusySlots(
          from: DateTime.now(),
          to: DateTime.now().add(const Duration(days: 7)),
        );

        calendarData = {
          'calendars': calendars.map((c) => {
            'id': c.id,
            'name': c.name,
            'pillar': c.detectedPillar,
            'isPrimary': c.isPrimary,
          }).toList(),
          'busy_slots': busySlots,
        };
      } catch (e) {
        // Si échec (non connecté Google), continuer avec calendrier vide
        debugPrint('⚠️ VertexAIService: Calendrier non disponible: $e');
      }

      // 2. Log de diagnostic
      debugPrint('🤖 ========== PAYLOAD GEMINI ==========');
      debugPrint('🤖 Calendriers envoyés: ${calendarData['calendars']}');
      debugPrint('🤖 Busy slots: ${(calendarData['busy_slots'] as List).length}');
      debugPrint('🤖 User language: ${userLangCode ?? "not set"}');
      debugPrint('🤖 =====================================');

      // 3. Construire le message contextuel avec les données réelles
      final langInstruction = userLangCode != null
          ? 'User Language: $userLangCode. Interact in this language, but keep JSON outputs exactly as defined in the master prompt.\n'
          : '';

      final contextualMessage = '''
${langInstruction}CONTEXTE RÉEL (PAYLOAD TECHNIQUE - NE PAS AFFICHER À L'UTILISATEUR):
${jsonEncode(calendarData)}

MESSAGE UTILISATEUR:
$userMessage
''';

      // 4. Envoyer au modèle avec le contexte
      final responseText = await _sendToModel(contextualMessage);

      // DEBUG: Afficher la réponse complète pour voir sa structure
      debugPrint('=== RESPONSE FROM GEMINI START ===');
      debugPrint(responseText);
      debugPrint('=== RESPONSE FROM GEMINI END ===');

      // 5. Ajouter la réponse d'Uly
      _messages.add(ChatMessage(
        text: responseText,
        isUser: false,
        timestamp: DateTime.now(),
      ));

      // Vérifier si le profil est complet
      await _checkForProfileCompletion(responseText);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Erreur de communication : $e';
      _isLoading = false;
      notifyListeners();
      debugPrint('VertexAIService.sendMessage error: $e');
    }
  }

  /// Vérifie si la réponse contient le JSON de profil complet.
  Future<void> _checkForProfileCompletion(String response) async {
    // Éviter les traitements répétés
    if (_isProfileComplete) return;

    // Réinitialiser le compteur si on a une vraie réponse (pas juste payload)
    if (!response.contains('Calendriers envoyés') && !response.contains('Busy slots')) {
      _payloadCheckCount = 0;
    } else {
      _payloadCheckCount++;
      if (_payloadCheckCount > 3) {
        debugPrint('⚠️ VertexAIService: Trop de payloads sans réponse utilisateur, arrêt');
        return;
      }
    }

    // Chercher les blocs JSON séparés par ---
    final rawBlocks = response.split('---').map((s) => s.trim()).toList();

    if (rawBlocks.isEmpty) {
      debugPrint('⚠️ VertexAIService: Aucun bloc trouvé');
      return;
    }

    try {
      // Parser chaque bloc JSON
      for (int i = 0; i < rawBlocks.length; i++) {
        String jsonString = _sanitizeJsonBlock(rawBlocks[i]);
        
        jsonString = jsonString.trim();
        if (jsonString.isEmpty) continue;

        try {
          final decoded = jsonDecode(jsonString) as Map<String, dynamic>;

          // Identifier et traiter chaque bloc
          if (decoded.containsKey('scores')) {
            _assessment = InitialAssessment.fromJson(decoded['scores'] as Map<String, dynamic>? ?? decoded);
            debugPrint('✅ VertexAIService: Assessment extrait');
          } else if (decoded.containsKey('quests')) {
            _quests = (decoded['quests'] as List)
                .map((q) => Quest.fromJson(q as Map<String, dynamic>))
                .toList();
            debugPrint('✅ VertexAIService: ${_quests.length} quêtes extraites');
          } else if (decoded.containsKey('actions')) {
            _actions = (decoded['actions'] as List)
                .map((a) => CalendarAction.fromJson(a as Map<String, dynamic>))
                .toList();
            debugPrint('✅ VertexAIService: ${_actions.length} actions extraites');
          } else if (decoded.containsKey('discovery_seeds')) {
            final seedsData = decoded['discovery_seeds'] as Map<String, dynamic>? ?? decoded;
            _seeds = DiscoverySeed.fromJson(seedsData);
            debugPrint('✅ VertexAIService: Seeds de découverte extraites');
          }
        } catch (e) {
          // Si erreur "unexpected character after JSON", chercher le dernier } et réessayer
          if (e.toString().contains("after") || e.toString().contains("Unexpected non-whitespace")) {
            final lastBrace = jsonString.lastIndexOf('}');
            if (lastBrace > 0) {
              String trimmedJson = jsonString.substring(0, lastBrace + 1);
              try {
                final decoded = jsonDecode(trimmedJson) as Map<String, dynamic>;
                
                if (decoded.containsKey('scores')) {
                  _assessment = InitialAssessment.fromJson(decoded);
                  debugPrint('✅ VertexAIService: Assessment extrait (retry)');
                } else if (decoded.containsKey('quests')) {
                  _quests = (decoded['quests'] as List)
                      .map((q) => Quest.fromJson(q as Map<String, dynamic>))
                      .toList();
                  debugPrint('✅ VertexAIService: ${_quests.length} quêtes extraites (retry)');
                } else if (decoded.containsKey('actions')) {
                  _actions = (decoded['actions'] as List)
                      .map((a) => CalendarAction.fromJson(a as Map<String, dynamic>))
                      .toList();
                  debugPrint('✅ VertexAIService: ${_actions.length} actions extraites (retry)');
                } else if (decoded.containsKey('discovery_seeds')) {
                  final seedsData = decoded['discovery_seeds'] as Map<String, dynamic>? ?? decoded;
                  _seeds = DiscoverySeed.fromJson(seedsData);
                  debugPrint('✅ VertexAIService: Seeds de découverte extraites (retry)');
                }
              } catch (e2) {
                debugPrint('⚠️ VertexAIService: Parse bloc $i échoué (après trim): $e2');
              }
            } else {
              debugPrint('⚠️ VertexAIService: Parse bloc $i échoué: $e');
            }
          } else {
            debugPrint('⚠️ VertexAIService: Parse bloc $i échoué: $e');
          }
        }
      }

      // Si on a TOUS les 4 blocs, c'est complet
      if (_assessment != null && _quests.isNotEmpty && _actions.isNotEmpty && _seeds != null) {
        _isProfileComplete = true;
        await _saveProfileToFirestore();
        debugPrint('✅ VertexAIService: Les 4 blocs extraits et sauvegardés - profil COMPLET');
      } else {
        debugPrint('⏳ VertexAIService: En attente des 4 blocs (assessment=${_assessment != null}, quests=${_quests.isNotEmpty}, actions=${_actions.isNotEmpty}, seeds=${_seeds != null})');
      }
    } catch (e) {
      debugPrint('⚠️ VertexAIService: Erreur parsing: $e');
    }
  }

  /// Strips ALL Markdown code fences and extracts the outermost JSON object.
  ///
  /// Handles: ```json, ```javascript, ```js, ```, and any other
  /// language-tagged fences Gemini might produce.
  String _sanitizeJsonBlock(String raw) {
    // Pass 1: Strip ALL markdown code fences (any language tag)
    // Matches ```json, ```javascript, ```js, ```, etc.
    var cleaned = raw.replaceAll(RegExp(r'```\w*\s*'), '');
    // Also strip standalone closing fences
    cleaned = cleaned.replaceAll('```', '');
    cleaned = cleaned.trim();

    // Pass 2: Extract the outermost balanced {...} using brace counting
    final openIdx = cleaned.indexOf('{');
    if (openIdx == -1) return '';

    int depth = 0;
    for (int i = openIdx; i < cleaned.length; i++) {
      if (cleaned[i] == '{') depth++;
      if (cleaned[i] == '}') depth--;
      if (depth == 0) {
        return cleaned.substring(openIdx, i + 1);
      }
    }

    // Unbalanced braces — return from first { to end
    return cleaned.substring(openIdx);
  }


  DateTime _startOfWeek(DateTime date) {
    final localDate = DateTime(date.year, date.month, date.day);
    return localDate.subtract(Duration(days: localDate.weekday - DateTime.monday));
  }

  DateTime? _buildTimeOnDate(DateTime date, String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return null;
    final parts = timeStr.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  DateTime? _buildEndTime(DateTime date, String? endTimeStr, int? durationMinutes, DateTime? startTime) {
    if (endTimeStr != null && endTimeStr.isNotEmpty) {
      return _buildTimeOnDate(date, endTimeStr);
    }
    if (durationMinutes != null && startTime != null) {
      return startTime.add(Duration(minutes: durationMinutes));
    }
    return null;
  }

  /// Calcule la progression basée sur la formule exponentielle adaptative
  /// Cette formule est utilisée pour calculer les points initiaux et pour l'ajoute de points lors de la rétrospective
  /// Formule: progression_finale = progression_initiale + beta * exp(alpha * difficulte) * (1 - progression_initiale / charlie)
  /// 
  /// Paramètres:
  /// - alpha: 0.5 (définit la courbe exponentielle en fonction de la difficulté)
  /// - beta: 4 (définit la vitesse de progression)
  /// - charlie: 110 (cap exponentiel inverse de la progression)
  double _calculateProgression(double progressionInitiale, int difficulte) {
    const double alpha = 0.5;
    const double beta = 4.0;
    const double charlie = 110.0;

    final double progressionFinale = progressionInitiale +
        beta *
            math.exp(alpha * difficulte) *
            (1 - progressionInitiale / charlie);

    return progressionFinale.clamp(0.0, charlie);
  }

  /// Récupère le score initial pour une sous-catégorie basée sur le JSON de Gemini
  /// Retourne le score DIRECTEMENT depuis le JSON (par ex: 70, 50, 30)
  /// Si la sous-catégorie n'existe pas, retourne 0.0 (pas de default)
  double _getInitialSubcategoryScore(
    InitialAssessment? assessment,
    String pillar,
    String subcategoryId,
  ) {
    // Si pas d'assessment, retourner 0.0 (pas de default)
    if (assessment == null) {
      return 0.0;
    }

    // Récupérer les données du pilier
    Map<String, dynamic>? pillarData;
    if (pillar == 'accomplishment') {
      pillarData = assessment.accomplishment;
    } else if (pillar == 'vitality') {
      pillarData = assessment.vitality;
    } else if (pillar == 'exploration') {
      pillarData = assessment.exploration;
    }

    if (pillarData == null || pillarData.isEmpty) {
      return 0.0;
    }

    // Retourner le score DIRECTEMENT du JSON Gemini
    // Le JSON contient par ex: {'expertise': 70, 'vision': 50, ...}
    final subcategoryValue = pillarData[subcategoryId];
    if (subcategoryValue is num) {
      return subcategoryValue.toDouble();
    }

    return 0.0;
  }

  /// Crée la structure des sous-catégories pour le pilier Accomplissement
  List<Map<String, dynamic>> _createAccomplishmentSubcategories(InitialAssessment? assessment) {
    const pillar = 'accomplishment';
    return [
      {
        'id': 'expertise',
        'name': 'Expertise',
        'meaning': 'Compétences et connaissances',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'expertise'),
        'maxPoints': 100.0,
      },
      {
        'id': 'vision',
        'name': 'Vision',
        'meaning': 'Clarté des objectifs',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'vision'),
        'maxPoints': 100.0,
      },
      {
        'id': 'efficacite',
        'name': 'Efficacité',
        'meaning': 'Productivité et résultats',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'efficacite'),
        'maxPoints': 100.0,
      },
      {
        'id': 'reseau',
        'name': 'Réseau',
        'meaning': 'Connections professionnelles',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'reseau'),
        'maxPoints': 100.0,
      },
      {
        'id': 'croissance',
        'name': 'Croissance',
        'meaning': 'Évolution et progrès',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'croissance'),
        'maxPoints': 100.0,
      },
    ];
  }

  /// Crée la structure des sous-catégories pour le pilier Vitalité
  List<Map<String, dynamic>> _createVitalitySubcategories(InitialAssessment? assessment) {
    const pillar = 'vitality';
    return [
      {
        'id': 'physique',
        'name': 'Physique',
        'meaning': 'Santé et fitness',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'physique'),
        'maxPoints': 100.0,
      },
      {
        'id': 'resilience',
        'name': 'Résilience',
        'meaning': 'Force mentale',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'resilience'),
        'maxPoints': 100.0,
      },
      {
        'id': 'recuperation',
        'name': 'Récupération',
        'meaning': 'Sommeil et repos',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'recuperation'),
        'maxPoints': 100.0,
      },
      {
        'id': 'discipline',
        'name': 'Discipline',
        'meaning': 'Routine et habitudes',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'discipline'),
        'maxPoints': 100.0,
      },
      {
        'id': 'equilibre',
        'name': 'Équilibre',
        'meaning': 'Harmonie vie-travail',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'equilibre'),
        'maxPoints': 100.0,
      },
    ];
  }

  /// Crée la structure des sous-catégories pour le pilier Exploration
  List<Map<String, dynamic>> _createExplorationSubcategories(InitialAssessment? assessment) {
    const pillar = 'exploration';
    return [
      {
        'id': 'curiosite',
        'name': 'Curiosité',
        'meaning': 'Ouverture à l\'apprentissage',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'curiosite'),
        'maxPoints': 100.0,
      },
      {
        'id': 'creativite',
        'name': 'Créativité',
        'meaning': 'Expression artistique',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'creativite'),
        'maxPoints': 100.0,
      },
      {
        'id': 'culture',
        'name': 'Culture',
        'meaning': 'Enrichissement culturel',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'culture'),
        'maxPoints': 100.0,
      },
      {
        'id': 'aventure',
        'name': 'Aventure',
        'meaning': 'Défis et nouvelles expériences',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'aventure'),
        'maxPoints': 100.0,
      },
      {
        'id': 'sociabilite',
        'name': 'Sociabilité',
        'meaning': 'Connexions humaines',
        'points': _getInitialSubcategoryScore(assessment, pillar, 'sociabilite'),
        'maxPoints': 100.0,
      },
    ];
  }

  /// Sauvegarde les structures complètes dans Firestore au niveau {uid}.
  /// Structure:
  /// users/{uid}/
  ///   ├─ scores/{year-month}/
  ///   │  ├─ accomplishment: {subcategories: [...SubPillarScore...]}
  ///   │  ├─ vitalite: {subcategories: [...SubPillarScore...]}
  ///   │  └─ exploration: {subcategories: [...SubPillarScore...]}
  ///   ├─ quests/items/
  ///   ├─ actions/items/
  ///   ├─ discovery_seeds/ (accomplishment_topics[], vitalityPreferences[], explorationInterests[], location_context{})
  ///   ├─ isOnboarded: true
  ///   └─ onboardingCompletedAt: timestamp
  Future<void> _saveProfileToFirestore() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final userDoc = _firestore.collection('users').doc(user.uid);

      // 1. Sauvegarder les scores avec nouvelle structure scores/{year-month}/{pillar}
      if (_assessment != null) {
        // Créer la clé du mois: YYYY-MM
        final now = DateTime.now();
        final monthKey = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
        
        final monthDocRef = userDoc.collection('scores').doc(monthKey);
        
        // Créer les subcategories pour chaque pilier basés sur le profil de l'utilisateur
        final accomplishmentSubcategories = _createAccomplishmentSubcategories(_assessment);
        final vitalitySubcategories = _createVitalitySubcategories(_assessment);
        final explorationSubcategories = _createExplorationSubcategories(_assessment);
        
        // Sauvegarder les 3 piliers dans le document du mois
        await monthDocRef.set({
          'accomplissement': {
            'subcategories': accomplishmentSubcategories,
          },
          'vitalite': {
            'subcategories': vitalitySubcategories,
          },
          'exploration': {
            'subcategories': explorationSubcategories,
          },
        }, SetOptions(merge: true));
        
        debugPrint('✅ Scores sauvegardés avec nouvelle structure scores/$monthKey/{pillar}');
      }

      // 2. Sauvegarder les quêtes
      if (_quests.isNotEmpty) {
        for (int i = 0; i < _quests.length; i++) {
          await userDoc.collection('quests').doc('quest_$i').set(
            _quests[i].toJson(),
          );
        }
        debugPrint('✅ ${_quests.length} quêtes sauvegardées');
      }

      // 3. Sauvegarder les actions calendaires - une action par jour
      if (_actions.isNotEmpty) {
        int actionIndex = 0;
        
        // Compteur d'actions par quest pour mettre à jour occurrencesPerWeek
        final Map<int, int> actionCountPerQuest = {};
        
        // Pour chaque action, créer une action séparée pour chaque jour
        for (int i = 0; i < _actions.length; i++) {
          final action = _actions[i];
          
          // Trouver la quest correspondante basée sur le pillar
          String? linkedQuestId;
          int? linkedQuestIndex;
          if (action.pillar != null) {
            for (int j = 0; j < _quests.length; j++) {
              if (_quests[j].targetPillar == action.pillar) {
                linkedQuestId = 'quest_$j';
                linkedQuestIndex = j;
                break;
              }
            }
          }
          
          // Si l'action n'a pas de jours, créer une seule action
          if (action.days.isEmpty) {
            final actionWithLink = CalendarAction(
              action: action.action,
              title: action.title,
              description: action.description,
              startTime: action.startTime,
              endTime: action.endTime,
              durationMinutes: action.durationMinutes,
              days: action.days,
              colorId: action.colorId,
              pillar: action.pillar,
              linkedQuestId: linkedQuestId,
            );
            await userDoc.collection('actions').doc('action_${actionIndex++}').set(
              actionWithLink.toJson(),
            );
            if (linkedQuestIndex != null) {
              actionCountPerQuest[linkedQuestIndex] = (actionCountPerQuest[linkedQuestIndex] ?? 0) + 1;
            }
          } else {
            // Créer une action pour chaque jour
            for (final day in action.days) {
              // Créer une copie de l'action avec seulement ce jour
              final actionForDay = CalendarAction(
                action: action.action,
                title: action.title,
                description: action.description,
                startTime: action.startTime,
                endTime: action.endTime,
                durationMinutes: action.durationMinutes,
                days: [day], // Un seul jour
                colorId: action.colorId,
                pillar: action.pillar,
                linkedQuestId: linkedQuestId,
              );
              
              await userDoc.collection('actions').doc('action_${actionIndex++}').set(
                actionForDay.toJson(),
              );
              if (linkedQuestIndex != null) {
                actionCountPerQuest[linkedQuestIndex] = (actionCountPerQuest[linkedQuestIndex] ?? 0) + 1;
              }
            }
          }
        }
        
        debugPrint('✅ $actionIndex actions sauvegardées (une par jour, liées aux quests)');

        // Mettre à jour occurrencesPerWeek pour chaque quest selon le nombre d'actions
        for (final MapEntry<int, int> entry in actionCountPerQuest.entries) {
          final questIndex = entry.key;
          final actionCount = entry.value;
          
          final updatedQuest = _quests[questIndex];
          await userDoc.collection('quests').doc('quest_$questIndex').set(
            {
              ...updatedQuest.toJson(),
              'occurrences_per_week': actionCount,
            },
            SetOptions(merge: true),
          );
        }
        debugPrint('✅ occurrencesPerWeek mis à jour pour ${actionCountPerQuest.length} quêtes');

        // Créer les événements uniquement pour la semaine en cours
        try {
          final calendarService = CalendarWriterService();
          final now = DateTime.now();
          final weekStart = _startOfWeek(now);
          final weekEnd = weekStart.add(const Duration(days: 6));
          final dayOfWeekMap = {
            'Mon': DateTime.monday,
            'Tue': DateTime.tuesday,
            'Wed': DateTime.wednesday,
            'Thu': DateTime.thursday,
            'Fri': DateTime.friday,
            'Sat': DateTime.saturday,
            'Sun': DateTime.sunday,
          };

          final planActions = <Map<String, dynamic>>[];

          for (final action in _actions) {
            for (final dayCode in action.days) {
              final targetDayOfWeek = dayOfWeekMap[dayCode];
              if (targetDayOfWeek == null) continue;

              final offset = targetDayOfWeek - DateTime.monday;
              final eventDate = weekStart.add(Duration(days: offset));
              if (eventDate.isBefore(weekStart) || eventDate.isAfter(weekEnd)) {
                continue;
              }
              if (eventDate.isBefore(DateTime(now.year, now.month, now.day))) {
                continue;
              }

              final startTime = _buildTimeOnDate(eventDate, action.startTime);
              final endTime = _buildEndTime(eventDate, action.endTime, action.durationMinutes, startTime);
              if (startTime == null || endTime == null || !endTime.isAfter(startTime)) {
                debugPrint('⚠️ Créneau invalide pour ${action.title} ($dayCode)');
                continue;
              }

              planActions.add({
                'title': action.title,
                'description': action.description ?? '',
                'start': startTime.toIso8601String(),
                'end': endTime.toIso8601String(),
                'pillar': action.pillar,
              });
            }
          }

          if (planActions.isNotEmpty) {
            await calendarService.applyPlanToCalendar({'actions': planActions});
            debugPrint('✅ Événements créés dans Google Calendar (semaine en cours)');
          }
        } catch (e) {
          debugPrint('⚠️ Erreur lors de la création des événements calendaires: $e');
        }
      }

      // 4. Sauvegarder les seeds de découverte directement (structure plate)
      if (_seeds != null) {
        await userDoc.collection('discovery_seeds').doc('_data').set(
          _seeds!.toJson(),
          SetOptions(merge: true),
        );
        debugPrint('✅ Seeds de découverte sauvegardées: ${_seeds!.accomplishmentTopics.length} topics accomplishment');
      }

      // Marquer l'onboarding comme terminé UNIQUEMENT si tous les 4 blocs sont présents
      if (_assessment != null && _quests.isNotEmpty && _actions.isNotEmpty && _seeds != null) {
        await userDoc.set({
          'isOnboarded': true,
          'onboardingCompletedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        debugPrint('✅ Profil COMPLET sauvegardé - isOnboarded=true');
      } else {
        debugPrint('⏳ En attente de tous les blocs pour marquer isOnboarded=true');
      }
    } catch (e) {
      _errorMessage = 'Erreur de sauvegarde : $e';
      debugPrint('VertexAIService._saveProfileToFirestore error: $e');
      rethrow;
    }
  }

  /// Change la langue et redémarre la session.
  Future<void> changeLanguage(SupportedLanguage language) async {
    if (language != _currentLanguage) {
      await initialize(language);
    }
  }

  /// Réinitialise la session de chat.
  Future<void> resetSession() async {
    _messages.clear();
    _isProfileComplete = false;
    _extractedProfile = null;
    _errorMessage = null;
    await initialize(_currentLanguage);
  }

  /// Ajoute un message système (comme si Uly parlait).
  /// 
  /// Utilisé pour les messages d'erreur ou d'information
  /// sans passer par l'IA.
  void addSystemMessage(String message) {
    _messages.add(ChatMessage(
      text: message,
      isUser: false,
      timestamp: DateTime.now(),
    ));
    notifyListeners();
  }
}