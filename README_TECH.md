# ITHA — Architecture de Référence

> **Version** : 1.0.0 · **Date** : 23 février 2026  
> **Stack** : Flutter 3.27+ / Firebase / Vertex AI (Gemini 2.5 Flash) / Google Cloud TTS & STT  
> **Cible** : iOS 13+ · Android 10+ · Web

---

## Table des matières

1. [Présentation de l'Architecture](#1-présentation-de-larchitecture)
2. [Stack Technique & Services](#2-stack-technique--services)
3. [Gestion de l'IA et des Prompts](#3-gestion-de-lia-et-des-prompts)
4. [L'Expérience Vocale (Mains-libres)](#4-lexpérience-vocale-mains-libres)
5. [Configurations Natives (iOS & Android)](#5-configurations-natives-ios--android)

---

## 1. Présentation de l'Architecture

### 1.1 Le concept Itha

Itha est un **compagnon de vie intelligent** qui accompagne l'utilisateur dans l'harmonisation de trois piliers fondamentaux :

| Pilier | Périmètre | Couleur UI |
|--------|-----------|------------|
| **Accomplissement** | Projets, travail, finances, compétences | `AppColors.accomplishment` |
| **Vitalité** | Santé physique/mentale, sommeil, spiritualité | `AppColors.vitality` |
| **Exploration** | Passions, curiosité, art, apprentissage | `AppColors.exploration` |

Chaque pilier est décomposé en **sous-catégories** scorées sur 100 points, stockées dans Firestore sous `users/{uid}/scores/{YYYY-MM}/`.

### 1.2 Uly's Squad — Architecture micro-services

L'interface utilisateur ne communique qu'avec **Uly**, le compagnon vocal. En coulisses, Uly orchestre une équipe de services spécialisés (la "Squad") :

```
┌──────────────────────────────────────────────────────┐
│                      UTILISATEUR                      │
│              (Voix ou Texte via chat)                 │
└────────────────────────┬─────────────────────────────┘
                         │
                   ┌─────▼──────┐
                   │    ULY     │  ← Compagnon visible (VertexAIService)
                   │  Gemini    │     Conversations, profiling, coaching
                   │  2.5 Flash │
                   └─────┬──────┘
                         │
          ┌──────────────┼──────────────┐
          │              │              │
    ┌─────▼─────┐  ┌────▼────┐  ┌─────▼──────┐
    │ Time      │  │ Voice   │  │ Response   │
    │ Architect │  │ Service │  │ Parser     │
    │           │  │ (Orch.) │  │            │
    └─────┬─────┘  └────┬────┘  └────────────┘
          │              │
    ┌─────▼─────┐  ┌────▼────┐
    │ Calendar  │  │ STT ↔   │
    │ Writer    │  │ TTS     │
    └───────────┘  └─────────┘
```

### 1.3 Tree du projet

```
lib/
├── config/
│   ├── app_theme.dart           ← Design system (couleurs, typographie)
│   └── uly_constants.dart       ← Constantes Uly, greetings FR/EN, modèle Gemini
│
├── core/
│   ├── models/                  ← Data classes (Task, Pillar, etc.)
│   └── services/                ← 14 services métier (détail §2)
│       ├── auth_service.dart
│       ├── vertex_ai_service.dart
│       ├── prompt_config_service.dart
│       ├── voice_service.dart
│       ├── stt_service.dart
│       ├── tts_service.dart
│       ├── response_parser.dart
│       ├── time_architect_service.dart
│       ├── calendar_writer_service.dart
│       ├── actions_service.dart
│       ├── scores_service.dart
│       ├── user_service.dart
│       ├── env_service.dart
│       └── theme_service.dart
│
├── features/
│   ├── onboarding/              ← Chat conversationnel + Architecte Temporel
│   ├── voice/                   ← Sélection identité sonore (Wavenet M/F)
│   ├── today/                   ← Vue journée (actions, piliers)
│   ├── calendar/                ← Google Calendar intégré
│   ├── progress/                ← Scores piliers, radar chart
│   ├── focus/                   ← Mode focus / deep work
│   ├── add_goal/                ← Ajout d'objectifs
│   ├── discover/                ← Graines de découverte
│   ├── notes/                   ← Journal
│   ├── profile/                 ← Profil utilisateur
│   └── home/                    ← MainLayout (BottomNav)
│
├── main.dart                    ← AuthGate, providers, routing
└── firebase_options.dart        ← Config auto-générée
```

### 1.4 Flux de navigation (AuthGate)

```
LoginScreen
    │
    ▼ (Google Sign-In réussi)
VoiceSelectionScreen          ← Choix voix M/F + preview TTS
    │
    ▼ (Sélection confirmée)
OnboardingChatScreen          ← Conversation avec Uly (3 piliers)
    │
    ▼ (Profil JSON extrait + isOnboarded = true)
MainLayout                    ← App complète (Today, Calendar, Progress...)
```

---

## 2. Stack Technique & Services

### 2.1 Dépendances principales

| Catégorie | Package | Version | Usage |
|-----------|---------|---------|-------|
| **Firebase** | `firebase_core` | ^3.7.0 | Initialisation |
| | `firebase_auth` | ^5.3.4 | Auth Google |
| | `cloud_firestore` | ^5.5.1 | Base de données temps réel |
| | `firebase_ai` | ^2.3.0 | Vertex AI / Gemini |
| | `firebase_app_check` | ^0.3.2+10 | Sécurité API |
| **Google** | `google_sign_in` | ^6.2.1 | OAuth Google (v6 API) |
| | `extension_google_sign_in_as_googleapis_auth` | ^2.0.12 | Client HTTP authentifié |
| | `googleapis` | ^13.2.0 | Calendar API |
| **Voix** | `speech_to_text` | ^7.3.0 | Reconnaissance vocale (on-device) |
| | `http` | ^1.2.0 | Appels Google Cloud TTS REST |
| **État** | `provider` | ^6.1.5+1 | State management |
| **Géoloc** | `geolocator` | ^14.0.2 | Position utilisateur |
| **Permissions** | `permission_handler` | ^12.0.1 | Micro, localisation |
| **Time** | `flutter_timezone` | ^5.0.1 | Timezone device |
| | `intl` | ^0.20.2 | Formatage dates FR/EN |

### 2.2 Inventaire des services

| Service | Fichier | Responsabilité |
|---------|---------|----------------|
| `AuthService` | `auth_service.dart` | Google Sign-In, Firebase Auth, client HTTP Calendar, Firestore user doc, stats de connexion |
| `VertexAIService` | `vertex_ai_service.dart` | Session Gemini 2.5 Flash, injection prompt dynamique, extraction profil JSON, sauvegarde Firestore |
| `PromptConfigService` | `prompt_config_service.dart` | Récupération prompts dynamiques depuis Firestore avec cache mémoire et fallback local |
| `VoiceService` | `voice_service.dart` | Orchestrateur vocal : STT → VertexAI → Parser → TTS (machine à états) |
| `SttService` | `stt_service.dart` | Speech-to-Text avec auto-détection FR/EN, gestion permissions micro |
| `TtsService` | `tts_service.dart` | Google Cloud TTS Wavenet (4 voix FR/EN × M/F), streaming par paragraphe |
| `ResponseParser` | `response_parser.dart` | Séparation texte narratif / blocs JSON, nettoyage markdown et séparateurs `---` |
| `TimeArchitectService` | `time_architect_service.dart` | Génération de planning hebdomadaire via Gemini backend + données calendrier |
| `CalendarWriterService` | `calendar_writer_service.dart` | Écriture Google Calendar API (CRUD événements), détection piliers par calendrier |
| `ActionsService` | `actions_service.dart` | CRUD actions quotidiennes, tri par heure, mapping vers piliers |
| `ScoresService` | `scores_service.dart` | Scores mensuels par pilier et sous-catégories, watch temps réel |
| `UserService` | `user_service.dart` | Préférences utilisateur Firestore (langue, voix) |
| `EnvService` | `env_service.dart` | Chargement `.env`, sélection API key par plateforme (iOS/Android/Web) |
| `ThemeService` | `theme_service.dart` | Gestion mode clair/sombre |

### 2.3 Modèle de données Firestore

```
users/{uid}/
├── firstName, email, isOnboarded, lastLogin
├── preferredLanguage           ← 'fr-FR' | 'en-US'
├── voiceGender                 ← 'masculine' | 'feminine'
│
├── profile/
│   └── stats/                  ← activeDays, activeStreakDays, consecutiveWeeks
│
├── scores/
│   └── {YYYY-MM}/              ← Score document mensuel
│       ├── accomplissement/    ← {subcategories: [{id, name, points, maxPoints}]}
│       ├── vitalite/
│       └── exploration/
│
├── actions/
│   └── {actionId}/             ← {title, pillar, days[], time, completed, note}
│
├── discovery_seeds/            ← Graines d'exploration générées par Uly
│
└── quests/                     ← Quêtes actives de l'utilisateur

system_config/
└── uly_onboarding_prompt/      ← Prompts dynamiques (system_prompt, greeting par langue)
```

---

## 3. Gestion de l'IA et des Prompts

### 3.1 Intégration Vertex AI (Gemini 2.5 Flash)

Le modèle est instancié via `firebase_ai` avec le SDK Flutter natif :

```dart
final model = FirebaseAI.googleAI().generativeModel(
  model: kUlyModelId,
  systemInstruction: Content.system(dynamicPrompt),
);
_chatSession = model.startChat();
```

**Flux d'initialisation** (`VertexAIService.initialize`) :
1. Récupère le prompt et le greeting depuis Firestore via `PromptConfigService`
2. Injecte le prénom utilisateur (`[Prénom]` → valeur réelle)
3. Passe le prompt comme `systemInstruction` au modèle
4. Envoie le greeting de manière transparente à Gemini
5. Gemini génère une réponse unifiée (bienvenue + piliers + question ouverte)

### 3.2 PromptConfigService — Prompts dynamiques

Le prompt d'Uly est stocké dans Firestore (`system_config/uly_onboarding_prompt`) pour permettre des mises à jour sans redéploiement de l'application.

**Mécanisme de résolution** :

```
PromptConfigService._fetchConfig()
    │
    ├── Cache mémoire valide → Retour immédiat (aucun appel réseau)
    │
    ├── Firestore lookup → Document trouvé → Cache + retour
    │
    └── Échec réseau / Document absent → Fallback vers uly_constants.dart
```

Le service expose deux méthodes principales :
- `fetchUlyPrompt(language)` — Retourne le system prompt pour la langue sélectionnée
- `fetchUlyGreeting(language)` — Retourne le message d'accueil localisé

Les prompts sont structurés par langue (`system_prompt.fr`, `system_prompt.en`, `greeting.fr`, `greeting.en`) dans un seul document Firestore. Ce design permet à l'équipe de modifier le comportement d'Uly, son ton et ses directives sans passer par un cycle de release.

### 3.3 Mode conversationnel vs parsing JSON strict

Uly fonctionne en deux modes selon le stade de l'interaction :

**Mode Conversationnel** (onboarding) :
- Dialogue libre avec l'utilisateur
- Compréhension de son parcours, objectifs, habitudes
- Ton chaleureux et empathique, adapté à la langue détectée

**Mode Extraction JSON** (fin d'onboarding) :
- Quand Uly a collecté suffisamment d'informations sur les 3 piliers, il produit un bloc JSON structuré contenant le résumé de chaque pilier avec un flag de complétion
- `_checkForProfileCompletion()` utilise une regex pour détecter et extraire ce JSON de la réponse
- Le profil est immédiatement sauvegardé dans Firestore
- Les sous-catégories de scoring sont créées automatiquement par des méthodes dédiées (`_createAccomplishmentSubcategories()`, `_createVitalitySubcategories()`, `_createExplorationSubcategories()`)

**ResponseParser** (post-onboarding) :
- Sépare chaque réponse d'Uly en `narrativeText` (pour TTS) et `jsonBlocks` (pour routage silencieux)
- Nettoie le markdown (`**`, `##`, listes à puces) pour un rendu vocal naturel
- Supprime les séparateurs `---` pour éviter les artéfacts TTS

### 3.4 Injection contextuelle

Chaque message envoyé à Gemini est enrichi automatiquement avec :
- **La langue utilisateur** détectée par le STT, sous forme d'instruction système dynamique (`User Language: fr-FR`)
- **Les données calendrier en temps réel** (liste des calendriers Google et créneaux occupés sur 7 jours)
- **Le message original** de l'utilisateur

Ce mécanisme d'injection permet à Uly de :
- Répondre dans la langue détectée
- Avoir connaissance des calendriers réels (zéro hallucination grâce à la règle de vérité stricte intégrée au prompt)
- Proposer des actions concrètes basées sur les créneaux disponibles

### 3.5 L'Architecte Temporel & le Rituel du Dimanche

**TimeArchitectService** est le planificateur hebdomadaire :

1. **Déclenchement** : Activé automatiquement à la fin de l'onboarding quand Uly prononce une phrase-clé de conclusion
2. **Entrée** : L'historique complet de la conversation sert de "Blueprint" (plan de vie)
3. **Traitement** : Envoyé à un modèle Gemini backend via Firestore (document mission)
4. **Sortie** : Un plan JSON avec des `scheduling_blueprints` (événements à créer)
5. **Écriture** : `CalendarWriterService` applique le plan sur Google Calendar via l'API REST

**Cycle de vie d'une mission** :
```
PENDING → PROCESSING → COMPLETED | ERROR
```

Le service écoute en temps réel le document mission via `listenToMission()` et réagit au changement de statut.

**Weekly Synthesizer (Rituel du Dimanche)** :
- Cloud Function déclenchée chaque dimanche soir via Cloud Scheduler
- Analyse les scores de la semaine écoulée depuis `scores/{YYYY-MM}`
- Génère un rapport synthétique via Gemini API
- Prépare les recommandations et ajustements pour la semaine suivante
- Alimente les suggestions proactives d'Uly lors de la prochaine session

---

## 4. L'Expérience Vocale (Mains-libres)

### 4.1 Machine à états vocale

`VoiceService` implémente un cycle d'interaction via un enum `VoiceMode` :

```
                    ┌──────────┐
                    │   IDLE   │ ← État de repos
                    └────┬─────┘
                         │ startVoiceInteraction()
                    ┌────▼─────┐
                    │LISTENING │ ← STT actif (micro ouvert)
                    └────┬─────┘
                         │ Transcription reçue
                    ┌────▼─────┐
                    │THINKING  │ ← Envoi à Gemini, attente réponse
                    └────┬─────┘
                         │ Réponse parsée
                    ┌────▼─────┐
                    │SPEAKING  │ ← TTS Wavenet (paragraphe par paragraphe)
                    └────┬─────┘
                         │ Lecture terminée
                    ┌────▼─────┐
                    │   IDLE   │ ← Retour au repos
                    └──────────┘
```

**Annulation** : `cancel()` interrompt à tout moment (STT stop ou TTS stop).

### 4.2 Détection de langue et persistance

| Situation | Comportement |
|-----------|-------------|
| **Premier usage** | `listenWithAutoDetection()` — tente FR puis EN, seuil de confiance ≥ 0.5 |
| **Détection réussie** | Sauvegarde dans Firestore via `UserService.updateUserLanguage()` |
| **Usage suivant** | `loadUserLanguage()` au boot → `listenWithLocale()` direct (aucune latence de détection) |

### 4.3 Voix Wavenet (TTS)

4 profils vocaux configurés dans `TtsService._voices` :

| Langue | Genre | Voice Name | SSML Gender |
|--------|-------|------------|-------------|
| FR | Féminin | `fr-FR-Wavenet-A` | FEMALE |
| FR | Masculin | `fr-FR-Wavenet-B` | MALE |
| EN | Féminin | `en-US-Wavenet-F` | FEMALE |
| EN | Masculin | `en-US-Wavenet-D` | MALE |

**Streaming par paragraphe** (`speakStreaming`) :
- Le texte est découpé en paragraphes via `ResponseParser.toParagraphs()`
- Chaque paragraphe est synthétisé puis joué séquentiellement
- Le premier paragraphe commence à être lu pendant que les suivants sont en cours de synthèse
- Réduit la latence perçue de ~2s à ~500ms

**Preview** (`previewVoice`) :
- Utilisé par `VoiceSelectionScreen` pour l'écoute comparative M/F
- Synthétise une phrase d'introduction localisée avec le profil vocal sélectionné

### 4.4 Sélection de l'identité sonore

`VoiceSelectionScreen` est le premier écran post-login :
- Design ITHA : fond `0xFF0F0F1A`, accent `0xFF6366F1`
- Deux cartes animées (Féminine / Masculine) avec glow sur sélection
- Tap sur une carte → `previewVoice()` → synthèse TTS immédiate
- Bouton "Continuer" → `UserService.updateUserVoice()` → Firestore
- Navigation vers `OnboardingChatScreen`

### 4.5 Gestion des permissions micro

`SttService.initialize()` gère le flux de permissions :

```
Permission.microphone.request()
    │
    ├── Accordée → _speech.initialize() → Prêt
    │
    ├── Refusée → Message narratif : "Uly a besoin du micro..."
    │
    └── Permanently Denied → Message : "Active-le dans Réglages > Itha > Microphone"
```

### 4.6 Sécurité des clés API (EnvService)

Les clés Google Cloud TTS sont gérées via un fichier `.env` (exclu de git via `.gitignore`). Aucune clé n'est hardcodée dans le code source.

`EnvService.activeApiKey` sélectionne automatiquement la clé correspondant à la plateforme d'exécution :

| Runtime | Détection | Variable .env |
|---------|-----------|---------------|
| Web | `kIsWeb` | `GOOGLE_CLOUD_API_KEY_WEB` |
| iOS | `Platform.isIOS` | `GOOGLE_CLOUD_API_KEY_IOS` |
| Android | `Platform.isAndroid` | `GOOGLE_CLOUD_API_KEY_ANDROID` |

En cas de clé manquante pour la plateforme détectée, un `StateError` explicite est levé avec le nom de la variable attendue.

---

## 5. Configurations Natives (iOS & Android)

### 5.1 iOS

#### Info.plist — Permissions déclaratives

```xml
<!-- Microphone (STT) -->
<key>NSMicrophoneUsageDescription</key>
<string>Itha a besoin du microphone pour la saisie vocale</string>

<!-- Reconnaissance vocale (STT) -->
<key>NSSpeechRecognitionUsageDescription</key>
<string>Itha utilise la reconnaissance vocale pour comprendre vos commandes</string>

<!-- Localisation -->
<key>NSLocationWhenInUseUsageDescription</key>
<string>Itha localise votre position pour calculer vos trajets</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>Itha utilise votre position en arrière-plan pour les alertes de trajet</string>

<!-- Google Sign-In URL Scheme -->
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>[REVERSED_CLIENT_ID from GoogleService-Info.plist]</string>
    </array>
  </dict>
</array>
```

#### Podfile — Configuration CocoaPods

```ruby
platform :ios, '13.0'               # Minimum iOS 13 (requis par Firebase + speech_to_text)

target 'Runner' do
  use_frameworks!                    # Requis pour Swift + Firebase
  flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '13.0'
    end
  end
end
```

#### AppDelegate.swift — Routage audio TTS

L'`AppDelegate` intègre le `FlutterMethodChannel` `com.itha.tts/audio` pour la lecture audio TTS native. L'implémentation gère :

1. **Réception** des données audio (MP3 bytes) depuis le channel Dart
2. **Configuration** de l'`AVAudioSession` en mode `.playAndRecord` avec l'option `.defaultToSpeaker`, garantissant que le son est routé vers le haut-parleur même pendant une session micro active
3. **Lecture** via `AVAudioPlayer` à partir des bytes reçus
4. **Synchronisation** via `AVAudioPlayerDelegate` : la `FlutterResult` n'est résolue qu'une fois `audioPlayerDidFinishPlaying` appelé, ce qui assure que le `await _playAudio()` côté Dart bloque correctement et empêche toute superposition de paragraphes (écho)

```swift
// Principe de synchronisation
channel.setMethodCallHandler { (call, result) in
    if call.method == "play" {
        self.pendingResult = result   // Stocké, PAS appelé immédiatement
        self.configureAudioSession()
        self.player = AVAudioPlayer(data: audioData)
        self.player.delegate = self   // → audioPlayerDidFinishPlaying
        self.player.play()
    } else if call.method == "stop" {
        self.player?.stop()
        result(nil)
    }
}

// AVAudioPlayerDelegate
func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    pendingResult?(nil)               // Résolution APRÈS fin de lecture
    pendingResult = nil
}
```

### 5.2 Android

#### AndroidManifest.xml — Permissions

```xml
<!-- Réseau (Firebase, API Google Cloud TTS) -->
<uses-permission android:name="android.permission.INTERNET"/>

<!-- Microphone (Speech-to-Text) -->
<uses-permission android:name="android.permission.RECORD_AUDIO"/>

<!-- Géolocalisation -->
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
```

#### MainActivity.kt — Platform Channel TTS

Le `MainActivity.kt` implémente le même channel `com.itha.tts/audio` via `MediaPlayer` :

1. **Réception** des bytes audio via `MethodChannel`
2. **Écriture** dans un fichier temporaire (`cacheDir`)
3. **Lecture** via `MediaPlayer.setDataSource()` sur le fichier temporaire
4. **Synchronisation** via `MediaPlayer.setOnCompletionListener` : le `result` Flutter n'est résolu qu'une fois la lecture terminée, garantissant le même comportement séquentiel que sur iOS
5. **Nettoyage** du fichier temporaire dans le listener de complétion

#### Configuration Gradle

- `minSdkVersion` : 21
- `compileSdkVersion` : 34+
- `google-services.json` : placé dans `android/app/`
- App Check : Play Integrity en production

---
