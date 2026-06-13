# ITHA — Reference Architecture

> **Version**: 1.0.0 · **Date**: February 23, 2026  
> **Stack**: Flutter 3.27+ / Firebase / Vertex AI (Gemini 2.5 Flash) / Google Cloud TTS & STT  
> **Target**: iOS 13+ · Android 10+ · Web

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Tech Stack & Services](#2-tech-stack--services)
3. [AI & Prompt Management](#3-ai--prompt-management)
4. [The Hands-Free Voice Experience](#4-the-hands-free-voice-experience)
5. [Native Configurations (iOS & Android)](#5-native-configurations-ios--android)

---

## 1. Architecture Overview

### 1.1 The Itha Concept

Itha is an **intelligent life companion** that guides users toward harmonizing three foundational pillars:

| Pillar | Scope | UI Color |
|--------|-------|----------|
| **Accomplishment** | Projects, work, finances, skills | `AppColors.accomplishment` |
| **Vitality** | Physical/mental health, sleep, spirituality | `AppColors.vitality` |
| **Exploration** | Passions, curiosity, art, learning | `AppColors.exploration` |

Each pillar is broken down into **subcategories** scored out of 100 points, stored in Firestore under `users/{uid}/scores/{YYYY-MM}/`.

### 1.2 Uly's Squad — Micro-Services Architecture

The user interface communicates exclusively with **Uly**, the voice companion. Behind the scenes, Uly orchestrates a team of specialized services (the "Squad"):

```
┌──────────────────────────────────────────────────────┐
│                        USER                           │
│              (Voice or Text via chat)                 │
└────────────────────────┬─────────────────────────────┘
                         │
                   ┌─────▼──────┐
                   │    ULY     │  ← Visible companion (VertexAIService)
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

### 1.3 Project Tree

```
lib/
├── config/
│   ├── app_theme.dart           ← Design system (colors, typography)
│   └── uly_constants.dart       ← Uly constants, FR/EN greetings, Gemini model
│
├── core/
│   ├── models/                  ← Data classes (Task, Pillar, etc.)
│   └── services/                ← 14 business services (details in §2)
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
│   ├── onboarding/              ← Conversational chat + Time Architect
│   ├── voice/                   ← Voice identity selection (Wavenet M/F)
│   ├── today/                   ← Daily view (actions, pillars)
│   ├── calendar/                ← Integrated Google Calendar
│   ├── progress/                ← Pillar scores, radar chart
│   ├── focus/                   ← Focus / deep work mode
│   ├── add_goal/                ← Goal creation
│   ├── discover/                ← Discovery seeds
│   ├── notes/                   ← Journal
│   ├── profile/                 ← User profile
│   └── home/                    ← MainLayout (BottomNav)
│
├── main.dart                    ← AuthGate, providers, routing
└── firebase_options.dart        ← Auto-generated config
```

### 1.4 Navigation Flow (AuthGate)

```
LoginScreen
    │
    ▼ (Google Sign-In successful)
VoiceSelectionScreen          ← M/F voice selection + TTS preview
    │
    ▼ (Selection confirmed)
OnboardingChatScreen          ← Conversation with Uly (3 pillars)
    │
    ▼ (JSON profile extracted + isOnboarded = true)
MainLayout                    ← Full app (Today, Calendar, Progress...)
```

---

## 2. Tech Stack & Services

### 2.1 Core Dependencies

| Category | Package | Version | Usage |
|----------|---------|---------|-------|
| **Firebase** | `firebase_core` | ^3.7.0 | Initialization |
| | `firebase_auth` | ^5.3.4 | Google Auth |
| | `cloud_firestore` | ^5.5.1 | Real-time database |
| | `firebase_ai` | ^2.3.0 | Vertex AI / Gemini |
| | `firebase_app_check` | ^0.3.2+10 | API security |
| **Google** | `google_sign_in` | ^6.2.1 | Google OAuth (v6 API) |
| | `extension_google_sign_in_as_googleapis_auth` | ^2.0.12 | Authenticated HTTP client |
| | `googleapis` | ^13.2.0 | Calendar API |
| **Voice** | `speech_to_text` | ^7.3.0 | On-device speech recognition |
| | `http` | ^1.2.0 | Google Cloud TTS REST calls |
| **State** | `provider` | ^6.1.5+1 | State management |
| **Geoloc** | `geolocator` | ^14.0.2 | User location |
| **Permissions** | `permission_handler` | ^12.0.1 | Microphone, location |
| **Time** | `flutter_timezone` | ^5.0.1 | Device timezone |
| | `intl` | ^0.20.2 | FR/EN date formatting |

### 2.2 Services Inventory

| Service | File | Responsibility |
|---------|------|----------------|
| `AuthService` | `auth_service.dart` | Google Sign-In, Firebase Auth, Calendar HTTP client, Firestore user doc, login stats |
| `VertexAIService` | `vertex_ai_service.dart` | Gemini 2.5 Flash session, dynamic prompt injection, JSON profile extraction, Firestore persistence |
| `PromptConfigService` | `prompt_config_service.dart` | Dynamic prompt retrieval from Firestore with in-memory caching and local fallback |
| `VoiceService` | `voice_service.dart` | Voice orchestrator: STT → VertexAI → Parser → TTS (state machine) |
| `SttService` | `stt_service.dart` | Speech-to-Text with FR/EN auto-detection, microphone permission handling |
| `TtsService` | `tts_service.dart` | Google Cloud TTS Wavenet (4 voices FR/EN × M/F), paragraph-based streaming |
| `ResponseParser` | `response_parser.dart` | Narrative text / JSON block separation, markdown cleanup and `---` separator removal |
| `TimeArchitectService` | `time_architect_service.dart` | Weekly schedule generation via Gemini backend + calendar data |
| `CalendarWriterService` | `calendar_writer_service.dart` | Google Calendar API write operations (CRUD events), pillar detection per calendar |
| `ActionsService` | `actions_service.dart` | Daily action CRUD, time-based sorting, pillar mapping |
| `ScoresService` | `scores_service.dart` | Monthly pillar and subcategory scores, real-time watch |
| `UserService` | `user_service.dart` | Firestore user preferences (language, voice) |
| `EnvService` | `env_service.dart` | `.env` loading, platform-aware API key selection (iOS/Android/Web) |
| `ThemeService` | `theme_service.dart` | Light/dark mode management |

### 2.3 Firestore Data Model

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
│   └── {YYYY-MM}/              ← Monthly score document
│       ├── accomplissement/    ← {subcategories: [{id, name, points, maxPoints}]}
│       ├── vitalite/
│       └── exploration/
│
├── actions/
│   └── {actionId}/             ← {title, pillar, days[], time, completed, note}
│
├── discovery_seeds/            ← Uly-generated exploration seeds
│
└── quests/                     ← Active user quests

system_config/
└── uly_onboarding_prompt/      ← Dynamic prompts (system_prompt, greeting per language)
```

---

## 3. AI & Prompt Management

### 3.1 Vertex AI Integration (Gemini 2.5 Flash)

The model is instantiated via `firebase_ai` using the native Flutter SDK:

```dart
final model = FirebaseAI.googleAI().generativeModel(
  model: kUlyModelId,
  systemInstruction: Content.system(dynamicPrompt),
);
_chatSession = model.startChat();
```

**Initialization flow** (`VertexAIService.initialize`):
1. Fetches the prompt and greeting from Firestore via `PromptConfigService`
2. Injects the user's first name (`[Prénom]` → actual value)
3. Passes the prompt as the model's `systemInstruction`
4. Sends the greeting transparently to Gemini
5. Gemini generates a unified response (welcome + pillars + open question)

### 3.2 PromptConfigService — Dynamic Prompts

Uly's prompt is stored in Firestore (`system_config/uly_onboarding_prompt`), enabling updates without redeploying the application.

**Resolution mechanism**:

```
PromptConfigService._fetchConfig()
    │
    ├── Valid in-memory cache → Immediate return (no network call)
    │
    ├── Firestore lookup → Document found → Cache + return
    │
    └── Network failure / Missing document → Fallback to uly_constants.dart
```

The service exposes two main methods:
- `fetchUlyPrompt(language)` — Returns the system prompt for the selected language
- `fetchUlyGreeting(language)` — Returns the localized greeting message

Prompts are structured by language (`system_prompt.fr`, `system_prompt.en`, `greeting.fr`, `greeting.en`) within a single Firestore document. This design allows the team to modify Uly's behavior, tone, and directives without going through a release cycle.

### 3.3 Conversational Mode vs Strict JSON Parsing

Uly operates in two modes depending on the interaction stage:

**Conversational Mode** (onboarding):
- Free-form dialogue with the user
- Understanding of their background, goals, and habits
- Warm and empathetic tone, adapted to the detected language

**JSON Extraction Mode** (end of onboarding):
- Once Uly has gathered sufficient information on all 3 pillars, it produces a structured JSON block containing a summary of each pillar with a completion flag
- `_checkForProfileCompletion()` uses a regex to detect and extract this JSON from the response
- The profile is immediately saved to Firestore
- Scoring subcategories are automatically created via dedicated methods (`_createAccomplishmentSubcategories()`, `_createVitalitySubcategories()`, `_createExplorationSubcategories()`)

**ResponseParser** (post-onboarding):
- Separates each Uly response into `narrativeText` (for TTS) and `jsonBlocks` (for silent routing)
- Cleans up markdown (`**`, `##`, bullet lists) for natural voice rendering
- Removes `---` separators to prevent TTS artifacts

### 3.4 Contextual Injection

Each message sent to Gemini is automatically enriched with:
- **User language** detected by STT, provided as a dynamic system instruction (`User Language: fr-FR`)
- **Real-time calendar data** (Google Calendar list and busy slots over 7 days)
- **The user's original message**

This injection mechanism enables Uly to:
- Respond in the detected language
- Have awareness of actual calendars (zero hallucination thanks to the strict truth rule embedded in the prompt)
- Suggest concrete actions based on available time slots

### 3.5 The Time Architect & The Sunday Ritual

**TimeArchitectService** is the weekly planner:

1. **Trigger**: Automatically activated at the end of onboarding when Uly speaks a concluding key phrase
2. **Input**: The full conversation history serves as a "Blueprint" (life plan)
3. **Processing**: Sent to a backend Gemini model via Firestore (mission document)
4. **Output**: A JSON plan containing `scheduling_blueprints` (events to create)
5. **Writing**: `CalendarWriterService` applies the plan to Google Calendar via the REST API

**Mission lifecycle**:
```
PENDING → PROCESSING → COMPLETED | ERROR
```

The service listens to the mission document in real time via `listenToMission()` and reacts to status changes.

**Weekly Synthesizer (Sunday Ritual)**:
- Cloud Function triggered every Sunday evening via Cloud Scheduler
- Analyzes the past week's scores from `scores/{YYYY-MM}`
- Generates a synthesized report via Gemini API
- Prepares recommendations and adjustments for the upcoming week
- Feeds Uly's proactive suggestions during the next session

---

## 4. The Hands-Free Voice Experience

### 4.1 Voice State Machine

`VoiceService` implements an interaction cycle via a `VoiceMode` enum:

```
                    ┌──────────┐
                    │   IDLE   │ ← Resting state
                    └────┬─────┘
                         │ startVoiceInteraction()
                    ┌────▼─────┐
                    │LISTENING │ ← STT active (microphone open)
                    └────┬─────┘
                         │ Transcription received
                    ┌────▼─────┐
                    │THINKING  │ ← Sent to Gemini, awaiting response
                    └────┬─────┘
                         │ Response parsed
                    ┌────▼─────┐
                    │SPEAKING  │ ← Wavenet TTS (paragraph by paragraph)
                    └────┬─────┘
                         │ Playback complete
                    ┌────▼─────┐
                    │   IDLE   │ ← Return to resting state
                    └──────────┘
```

**Cancellation**: `cancel()` interrupts at any point (STT stop or TTS stop).

### 4.2 Language Detection & Persistence

| Scenario | Behavior |
|----------|----------|
| **First use** | `listenWithAutoDetection()` — tries FR then EN, confidence threshold ≥ 0.5 |
| **Successful detection** | Saved to Firestore via `UserService.updateUserLanguage()` |
| **Subsequent use** | `loadUserLanguage()` at boot → direct `listenWithLocale()` (no detection latency) |

### 4.3 Wavenet Voices (TTS)

4 voice profiles configured in `TtsService._voices`:

| Language | Gender | Voice Name | SSML Gender |
|----------|--------|------------|-------------|
| FR | Female | `fr-FR-Wavenet-A` | FEMALE |
| FR | Male | `fr-FR-Wavenet-B` | MALE |
| EN | Female | `en-US-Wavenet-F` | FEMALE |
| EN | Male | `en-US-Wavenet-D` | MALE |

**Paragraph-based streaming** (`speakStreaming`):
- Text is split into paragraphs via `ResponseParser.toParagraphs()`
- Each paragraph is synthesized then played sequentially
- The first paragraph starts playing while subsequent ones are being synthesized
- Reduces perceived latency from ~2s to ~500ms

**Preview** (`previewVoice`):
- Used by `VoiceSelectionScreen` for M/F comparative listening
- Synthesizes a localized introduction phrase using the selected voice profile

### 4.4 Voice Identity Selection

`VoiceSelectionScreen` is the first post-login screen:
- ITHA design: background `0xFF0F0F1A`, accent `0xFF6366F1`
- Two animated cards (Female / Male) with glow effect on selection
- Tap on a card → `previewVoice()` → immediate TTS synthesis
- "Continue" button → `UserService.updateUserVoice()` → Firestore
- Navigation to `OnboardingChatScreen`

### 4.5 Microphone Permission Handling

`SttService.initialize()` manages the permission flow:

```
Permission.microphone.request()
    │
    ├── Granted → _speech.initialize() → Ready
    │
    ├── Denied → Narrative message: "Uly needs microphone access..."
    │
    └── Permanently Denied → Message: "Enable it in Settings > Itha > Microphone"
```

### 4.6 API Key Security (EnvService)

Google Cloud TTS keys are managed via a `.env` file (excluded from git via `.gitignore`). No keys are hardcoded in the source code.

`EnvService.activeApiKey` automatically selects the key matching the runtime platform:

| Runtime | Detection | .env Variable |
|---------|-----------|---------------|
| Web | `kIsWeb` | `GOOGLE_CLOUD_API_KEY_WEB` |
| iOS | `Platform.isIOS` | `GOOGLE_CLOUD_API_KEY_IOS` |
| Android | `Platform.isAndroid` | `GOOGLE_CLOUD_API_KEY_ANDROID` |

If the key for the detected platform is missing, an explicit `StateError` is thrown with the expected variable name.

---

## 5. Native Configurations (iOS & Android)

### 5.1 iOS

#### Info.plist — Declarative Permissions

```xml
<!-- Microphone (STT) -->
<key>NSMicrophoneUsageDescription</key>
<string>Itha needs microphone access for voice input</string>

<!-- Speech Recognition (STT) -->
<key>NSSpeechRecognitionUsageDescription</key>
<string>Itha uses speech recognition to understand your commands</string>

<!-- Location -->
<key>NSLocationWhenInUseUsageDescription</key>
<string>Itha accesses your location to calculate your commutes</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>Itha uses your background location for commute alerts</string>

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

#### Podfile — CocoaPods Configuration

```ruby
platform :ios, '13.0'               # Minimum iOS 13 (required by Firebase + speech_to_text)

target 'Runner' do
  use_frameworks!                    # Required for Swift + Firebase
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

#### AppDelegate.swift — TTS Audio Routing

The `AppDelegate` integrates the `FlutterMethodChannel` `com.itha.tts/audio` for native TTS audio playback. The implementation handles:

1. **Reception** of audio data (MP3 bytes) from the Dart channel
2. **Configuration** of `AVAudioSession` in `.playAndRecord` mode with the `.defaultToSpeaker` option, ensuring that audio is routed through the speaker even during an active microphone session
3. **Playback** via `AVAudioPlayer` from the received bytes
4. **Synchronization** via `AVAudioPlayerDelegate`: the `FlutterResult` is only resolved once `audioPlayerDidFinishPlaying` is called, ensuring that `await _playAudio()` on the Dart side blocks correctly and prevents any paragraph overlap (echo)

```swift
// Synchronization principle
channel.setMethodCallHandler { (call, result) in
    if call.method == "play" {
        self.pendingResult = result   // Stored, NOT called immediately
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
    pendingResult?(nil)               // Resolution AFTER playback ends
    pendingResult = nil
}
```

### 5.2 Android

#### AndroidManifest.xml — Permissions

```xml
<!-- Network (Firebase, Google Cloud TTS API) -->
<uses-permission android:name="android.permission.INTERNET"/>

<!-- Microphone (Speech-to-Text) -->
<uses-permission android:name="android.permission.RECORD_AUDIO"/>

<!-- Geolocation -->
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
```

#### MainActivity.kt — TTS Platform Channel

`MainActivity.kt` implements the same `com.itha.tts/audio` channel via `MediaPlayer`:

1. **Reception** of audio bytes via `MethodChannel`
2. **Writing** to a temporary file (`cacheDir`)
3. **Playback** via `MediaPlayer.setDataSource()` on the temporary file
4. **Synchronization** via `MediaPlayer.setOnCompletionListener`: the Flutter `result` is only resolved once playback is complete, ensuring the same sequential behavior as on iOS
5. **Cleanup** of the temporary file within the completion listener

#### Gradle Configuration

- `minSdkVersion`: 21
- `compileSdkVersion`: 34+
- `google-services.json`: placed in `android/app/`
- App Check: Play Integrity in production
