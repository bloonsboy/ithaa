import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../services/user_service.dart';

/// Lightweight i18n system — no external packages.
///
/// Why this approach: avoids the complexity of `flutter_localizations` or
/// `intl` ARB files for a small, known set of strings. The dictionary lives
/// in a single file, and `context.tr()` keeps call-sites clean.
class AppTranslations {
  AppTranslations._();

  static const Map<String, Map<String, String>> translations = {
    // ─────────────────────────────────────────────────────────────────
    // FRANÇAIS
    // ─────────────────────────────────────────────────────────────────
    'fr': {
      // ── Profile Screen ──
      'profile_voyageur': 'voyageur d\'Ithaque',
      'member_since': 'Membre depuis —',
      'member_since_date': 'Membre depuis le',
      'stat_active_days': 'Jours actifs',
      'stat_objectives': 'Objectifs complétés',
      'stat_weeks': 'Semaines consécutives',
      'settings': 'Paramètres',
      'theme': 'Thème de l\'application',
      'theme_currently_light': 'Actuellement : Clair',
      'theme_currently_dark': 'Actuellement : Sombre',
      'choose_theme': 'Choisir un thème',
      'theme_light': 'Clair',
      'theme_light_desc': 'Thème doux et apaisant',
      'theme_dark': 'Sombre',
      'theme_dark_desc': 'Idéal pour la nuit',
      'close': 'Fermer',
      'language': 'Langue d\'Uly',
      'language_currently_fr': 'Actuellement : Français',
      'language_currently_en': 'Actuellement : English',
      'uly_guide': 'Uly, votre guide',
      'uly_role': 'Agent IA personnel',
      'uly_description':
          'Uly vous accompagne dans votre voyage vers Ithaque, en vous aidant à organiser vos objectifs et à progresser chaque jour.',
      'logout': 'Se déconnecter',

      // ── Discover Screen ──
      'discovery_title': 'Découverte',
      'discovery_subtitle':
          'Des recommandations personnalisées selon vos centres d\'intérêt',
      'cat_all': 'Tout',
      'cat_art': 'Art & Culture',
      'cat_wellness': 'Bien-être',
      'cat_food': 'Gastronomie',
      'cat_learning': 'Apprentissage',
      'cat_music': 'Musique',
      'cat_discovery': 'Découverte',
      'loading_error': 'Impossible de charger les recommandations.',
      'empty_state': 'Uly prépare vos recommandations\npour demain matin.',

      // ── Radar ──
      'radar_title': 'Radar de Découverte',
      'radar_precision': 'Précision',
      'radar_balance': 'Équilibre',
      'radar_curiosity': 'Curiosité',
      'radar_desc_1':
          'Uly se concentrera strictement sur vos intérêts exacts.',
      'radar_desc_2':
          'Un équilibre parfait entre vos habitudes et de nouvelles suggestions.',
      'radar_desc_3': 'Exploration totale. Laissez Uly vous surprendre.',
      'radar_apply': 'Appliquer',
      'radar_snackbar':
          'Radar ajusté pour les découvertes de demain matin 🌅',

      // ── Type badges ──
      'type_event': 'Événement',
      'type_article': 'Article',
      'type_video': 'Vidéo',
      'type_podcast': 'Podcast',
      'type_default': 'Contenu',

      // ── Bottom Navigation ──
      'nav_discover': 'Découverte',
      'nav_progress': 'Progression',
      'nav_today': 'Aujourd\'hui',
      'nav_notes': 'Notes',
      'nav_profile': 'Profil',

      // ── Today Screen ──
      'today_title': 'Aujourd\'hui',
      'today_focus': 'Focus',
      'today_progress': 'Progression du jour',
      'today_loading_error':
          'Impossible de charger les tâches du jour. Vérifie ta connexion.',
      'today_percent_done': 'complété',
      'today_start_day': 'Commencez votre journée',
      'today_no_tasks': 'Aucune tâche pour ce pilier aujourd\'hui',
      'today_completed': 'complétés',
      'today_add_note': 'Ajouter une note',
      'today_note_subtitle': 'Partagez vos réflexions et sentiments',
      'today_note_hint':
          '💭 Comment s\'est passé cet objectif ? Comment vous sentez-vous ?',
      'today_chars': 'caractères',
      'today_ready': '✓ Prêt à enregistrer',
      'today_cancel': 'Annuler',
      'today_save': 'Enregistrer',

      // ── Pillar labels (enum-level) ──
      'pillar_accomplissement': 'Accomplissement',
      'pillar_accomplissement_desc': 'Carrière et compétences',
      'pillar_vitalite': 'Vitalité',
      'pillar_vitalite_desc': 'Santé et énergie',
      'pillar_exploration': 'Exploration',
      'pillar_exploration_desc': 'Curiosité et créativité',

      // ── Pillar enum descriptions (today_screen) ──
      'accomplissement': 'Accomplissement',
      'accomplissement_desc': 'Vos objectifs et projets',
      'vitalite': 'Vitalité',
      'vitalite_desc': 'Votre santé et bien-être',
      'exploration': 'Exploration',
      'exploration_desc': 'Découvertes et expériences',

      // ── Pillar gods (progress_screen) ──
      'god_accomplissement': 'Athéna',
      'god_accomplissement_desc': 'Déesse de la sagesse et de la stratégie',
      'god_vitalite': 'Apollon',
      'god_vitalite_desc': 'Dieu de la lumière et de la santé',
      'god_exploration': 'Hermès',
      'god_exploration_desc': 'Messager des dieux et guide des voyageurs',

      // ── Sub-pillar names (progress radar) ──
      // Accomplissement
      'sub_expertise': 'Expertise',
      'sub_vision': 'Vision',
      'sub_efficacite': 'Efficacité',
      'sub_reseau': 'Réseau',
      'sub_apprentissage': 'Apprentissage',
      'sub_croissance': 'Croissance',
      // Vitalité
      'sub_physique': 'Physique',
      'sub_mental': 'Mental',
      'sub_recuperation': 'Récupération',
      'sub_discipline': 'Discipline',
      'sub_equilibre': 'Équilibre',
      'sub_resilience': 'Résilience',
      // Exploration
      'sub_curiosite': 'Curiosité',
      'sub_creativite': 'Créativité',
      'sub_culture': 'Culture',
      'sub_aventure': 'Aventure',
      'sub_social': 'Social',
      'sub_sociabilite': 'Sociabilité',

      // ── Sub-pillar meanings ──
      'meaning_expertise': 'Hard Skills, Maîtrise métier',
      'meaning_vision': 'Stratégie, capacité à voir loin',
      'meaning_efficacite': 'Productivité, capacité à livrer',
      'meaning_reseau': 'Influence, connexions',
      'meaning_apprentissage': 'Capacité à apprendre et à évoluer',
      'meaning_croissance': 'Développement personnel et professionnel',
      'meaning_physique': 'Énergie, cardio, force',
      'meaning_mental': 'Gestion du stress',
      'meaning_recuperation': 'Sommeil, repos',
      'meaning_discipline': 'Tenue des habitudes',
      'meaning_equilibre': 'Alignement personnel',
      'meaning_resilience': 'Capacité à surmonter les difficultés',
      'meaning_curiosite': 'Envie d\'apprendre hors métier',
      'meaning_creativite': 'Pratique artistique ou maker',
      'meaning_culture': 'Ouverture intellectuelle',
      'meaning_aventure': 'Sortie de sa zone de confort',
      'meaning_social': 'Rencontre hors cercle pro',
      'meaning_sociabilite': 'Relations humaines et empathie',

      // ── Progress Screen ──
      'progress_title': 'Progression',
      'progress_subtitle': 'Vos constellations divines',
      'progress_points': 'Points',
      'progress_tap_details': 'Toucher pour voir les détails →',
      'progress_back': 'Retour',
      'progress_hide_prev': 'Masquer le mois précédent',
      'progress_show_prev': 'Afficher le mois précédent',
      'progress_started': 'Vous venez de commencer votre aventure.',
      'progress_category_details': 'Détails par catégorie',
      'compare_history': 'Comparer l\'historique',
      'compare_select_month': 'Sélectionner un mois',
      'compare_legend_current': 'Actuel',
      'compare_legend_historical': 'Historique',
      'dev_generate_jan': 'DEV: Générer Janvier',
      'dev_generate_success': 'Données de janvier générées ✓',
      'dev_gen_discovery': 'DEV: Gen Discovery',
      'dev_gen_discovery_success': 'Mock Découverte généré ✓',
      'url_error': 'Impossible d\'ouvrir ce lien',

      // ── Focus Screen ──
      'focus_mode': 'Mode Focus',
      'focus_subtitle': 'Concentrez-vous sur votre objectif',
      'focus_short_break': 'Pause courte',
      'focus_short_break_sub': 'Respirez et détendez-vous',
      'focus_long_break': 'Pause longue',
      'focus_long_break_sub': 'Félicitations ! Profitez de ce repos',
      'focus_customize': 'Personnaliser le chrono',
      'focus_work': 'Travail (min)',
      'focus_short': 'Pause courte (min)',
      'focus_long': 'Pause longue (min)',
      'focus_save': 'Enregistrer',

      // ── Notes Screen ──
      'notes_tab_notes': 'Notes',
      'notes_tab_retros': 'Rétrospectives',
      'notes_filter_all': 'Tous',
      'notes_empty': 'Aucune note',
      'notes_empty_pillar': 'Aucune note pour ce pilier',
      'notes_retros_placeholder': 'Les rétrospectives apparaîtront ici',
      'notes_retros_subtitle':
          'Chaque dimanche, Uly crée un résumé de votre semaine',
    },

    // ─────────────────────────────────────────────────────────────────
    // ENGLISH
    // ─────────────────────────────────────────────────────────────────
    'en': {
      // ── Profile Screen ──
      'profile_voyageur': 'voyager of Ithaca',
      'member_since': 'Member since —',
      'member_since_date': 'Member since',
      'stat_active_days': 'Active days',
      'stat_objectives': 'Objectives completed',
      'stat_weeks': 'Consecutive weeks',
      'settings': 'Settings',
      'theme': 'App Theme',
      'theme_currently_light': 'Currently: Light',
      'theme_currently_dark': 'Currently: Dark',
      'choose_theme': 'Choose a theme',
      'theme_light': 'Light',
      'theme_light_desc': 'Soft and soothing theme',
      'theme_dark': 'Dark',
      'theme_dark_desc': 'Perfect for nighttime',
      'close': 'Close',
      'language': 'Uly\'s Language',
      'language_currently_fr': 'Currently: Français',
      'language_currently_en': 'Currently: English',
      'uly_guide': 'Uly, your guide',
      'uly_role': 'Personal AI Agent',
      'uly_description':
          'Uly accompanies you on your journey to Ithaca, helping you organize your goals and progress every day.',
      'logout': 'Log out',

      // ── Discover Screen ──
      'discovery_title': 'Discovery',
      'discovery_subtitle':
          'Personalized recommendations based on your interests',
      'cat_all': 'All',
      'cat_art': 'Art & Culture',
      'cat_wellness': 'Wellness',
      'cat_food': 'Food',
      'cat_learning': 'Learning',
      'cat_music': 'Music',
      'cat_discovery': 'Discovery',
      'loading_error': 'Unable to load recommendations.',
      'empty_state':
          'Uly is preparing your recommendations\nfor tomorrow morning.',

      // ── Radar ──
      'radar_title': 'Discovery Radar',
      'radar_precision': 'Precision',
      'radar_balance': 'Balance',
      'radar_curiosity': 'Curiosity',
      'radar_desc_1': 'Uly will focus strictly on your exact interests.',
      'radar_desc_2':
          'A perfect balance between your habits and new suggestions.',
      'radar_desc_3': 'Full exploration. Let Uly surprise you.',
      'radar_apply': 'Apply',
      'radar_snackbar':
          'Radar adjusted for tomorrow morning\'s discoveries 🌅',

      // ── Type badges ──
      'type_event': 'Event',
      'type_article': 'Article',
      'type_video': 'Video',
      'type_podcast': 'Podcast',
      'type_default': 'Content',

      // ── Bottom Navigation ──
      'nav_discover': 'Discover',
      'nav_progress': 'Progress',
      'nav_today': 'Today',
      'nav_notes': 'Notes',
      'nav_profile': 'Profile',

      // ── Today Screen ──
      'today_title': 'Today',
      'today_focus': 'Focus',
      'today_progress': 'Today\'s Progress',
      'today_loading_error':
          'Unable to load today\'s tasks. Check your connection.',
      'today_percent_done': 'completed',
      'today_start_day': 'Start your day',
      'today_no_tasks': 'No tasks for this pillar today',
      'today_completed': 'completed',
      'today_add_note': 'Add a note',
      'today_note_subtitle': 'Share your thoughts and feelings',
      'today_note_hint':
          '💭 How did this goal go? How are you feeling?',
      'today_chars': 'characters',
      'today_ready': '✓ Ready to save',
      'today_cancel': 'Cancel',
      'today_save': 'Save',

      // ── Pillar labels (enum-level) ──
      'pillar_accomplissement': 'Accomplishment',
      'pillar_accomplissement_desc': 'Career and skills',
      'pillar_vitalite': 'Vitality',
      'pillar_vitalite_desc': 'Health and energy',
      'pillar_exploration': 'Exploration',
      'pillar_exploration_desc': 'Curiosity and creativity',

      // ── Pillar enum descriptions (today_screen) ──
      'accomplissement': 'Accomplishment',
      'accomplissement_desc': 'Your goals and projects',
      'vitalite': 'Vitality',
      'vitalite_desc': 'Your health and well-being',
      'exploration': 'Exploration',
      'exploration_desc': 'Discoveries and experiences',

      // ── Pillar gods (progress_screen) ──
      'god_accomplissement': 'Athena',
      'god_accomplissement_desc': 'Goddess of wisdom and strategy',
      'god_vitalite': 'Apollo',
      'god_vitalite_desc': 'God of light and health',
      'god_exploration': 'Hermes',
      'god_exploration_desc': 'Messenger of the gods and guide of travelers',

      // ── Sub-pillar names (progress radar) ──
      // Achievement
      'sub_expertise': 'Expertise',
      'sub_vision': 'Vision',
      'sub_efficacite': 'Efficiency',
      'sub_reseau': 'Network',
      'sub_apprentissage': 'Learning',
      'sub_croissance': 'Growth',
      // Vitality
      'sub_physique': 'Physical',
      'sub_mental': 'Mental',
      'sub_recuperation': 'Recovery',
      'sub_discipline': 'Discipline',
      'sub_equilibre': 'Balance',
      'sub_resilience': 'Resilience',
      // Exploration
      'sub_curiosite': 'Curiosity',
      'sub_creativite': 'Creativity',
      'sub_culture': 'Culture',
      'sub_aventure': 'Adventure',
      'sub_social': 'Social',
      'sub_sociabilite': 'Sociability',

      // ── Sub-pillar meanings ──
      'meaning_expertise': 'Hard skills, craft mastery',
      'meaning_vision': 'Strategy, long-term thinking',
      'meaning_efficacite': 'Productivity, ability to deliver',
      'meaning_reseau': 'Influence, connections',
      'meaning_apprentissage': 'Ability to learn and grow',
      'meaning_croissance': 'Personal and professional development',
      'meaning_physique': 'Energy, cardio, strength',
      'meaning_mental': 'Stress management',
      'meaning_recuperation': 'Sleep, rest',
      'meaning_discipline': 'Habit consistency',
      'meaning_equilibre': 'Personal alignment',
      'meaning_resilience': 'Ability to overcome challenges',
      'meaning_curiosite': 'Learning beyond your field',
      'meaning_creativite': 'Artistic or maker practice',
      'meaning_culture': 'Intellectual openness',
      'meaning_aventure': 'Stepping out of your comfort zone',
      'meaning_social': 'Meeting people outside your circle',
      'meaning_sociabilite': 'Human relationships and empathy',

      // ── Progress Screen ──
      'progress_title': 'Progress',
      'progress_subtitle': 'Your divine constellations',
      'progress_points': 'Points',
      'progress_tap_details': 'Tap to see details →',
      'progress_back': 'Back',
      'progress_hide_prev': 'Hide previous month',
      'progress_show_prev': 'Show previous month',
      'progress_started': 'You just started your adventure.',
      'progress_category_details': 'Details by category',
      'compare_history': 'Compare history',
      'compare_select_month': 'Select a month',
      'compare_legend_current': 'Current',
      'compare_legend_historical': 'Historical',
      'dev_generate_jan': 'DEV: Generate Jan',
      'dev_generate_success': 'January data generated ✓',
      'dev_gen_discovery': 'DEV: Gen Discovery',
      'dev_gen_discovery_success': 'Discovery mock generated ✓',
      'url_error': 'Could not open this link',

      // ── Focus Screen ──
      'focus_mode': 'Focus Mode',
      'focus_subtitle': 'Concentrate on your goal',
      'focus_short_break': 'Short Break',
      'focus_short_break_sub': 'Breathe and relax',
      'focus_long_break': 'Long Break',
      'focus_long_break_sub': 'Congratulations! Enjoy this rest',
      'focus_customize': 'Customize timer',
      'focus_work': 'Work (min)',
      'focus_short': 'Short break (min)',
      'focus_long': 'Long break (min)',
      'focus_save': 'Save',

      // ── Notes Screen ──
      'notes_tab_notes': 'Notes',
      'notes_tab_retros': 'Retrospectives',
      'notes_filter_all': 'All',
      'notes_empty': 'No notes',
      'notes_empty_pillar': 'No notes for this pillar',
      'notes_retros_placeholder': 'Retrospectives will appear here',
      'notes_retros_subtitle':
          'Every Sunday, Uly creates a summary of your week',
    },
  };
}

/// Convenience extension — resolves translations inline via `context.tr('key')`.
///
/// Uses [UserService.preferredLanguage] as the locale key.
/// Pass `listen: false` inside callbacks (onPressed, onTap, .then) to avoid
/// the "Tried to listen from outside the widget tree" Provider assertion.
/// Falls back to the raw key if no translation is found.
extension LocalizationExt on BuildContext {
  String tr(String key, {bool listen = true}) {
    final lang = listen
        ? watch<UserService>().preferredLanguage
        : read<UserService>().preferredLanguage;
    return AppTranslations.translations[lang]?[key] ?? key;
  }
}
