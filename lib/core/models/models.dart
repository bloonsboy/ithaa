/// Types de piliers disponibles dans l'application
enum Pillar {
  accomplissement,
  vitalite,
  exploration;

  String get label {
    switch (this) {
      case Pillar.accomplissement:
        return 'Accomplissement';
      case Pillar.vitalite:
        return 'Vitalité';
      case Pillar.exploration:
        return 'Exploration';
    }
  }

  String get icon {
    switch (this) {
      case Pillar.accomplissement:
        return 'A';
      case Pillar.vitalite:
        return 'V';
      case Pillar.exploration:
        return 'E';
    }
  }

  String get description {
    switch (this) {
      case Pillar.accomplissement:
        return 'Vos objectifs et projets';
      case Pillar.vitalite:
        return 'Votre santé et bien-être';
      case Pillar.exploration:
        return 'Découvertes et expériences';
    }
  }
}

/// Modèle pour une tâche/objectif
class Task {
  final String id;
  final String title;
  final Pillar pillar;
  final bool completed;
  final String? note;
  final int? rating;
  final DateTime? dueDate;
  final String? time;

  Task({
    required this.id,
    required this.title,
    required this.pillar,
    this.completed = false,
    this.note,
    this.rating,
    this.dueDate,
    this.time,
  });

  Task copyWith({
    String? id,
    String? title,
    Pillar? pillar,
    bool? completed,
    String? note,
    int? rating,
    DateTime? dueDate,
    String? time,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      pillar: pillar ?? this.pillar,
      completed: completed ?? this.completed,
      note: note ?? this.note,
      rating: rating ?? this.rating,
      dueDate: dueDate ?? this.dueDate,
      time: time ?? this.time,
    );
  }

  // TODO: Ajouter toJSON() et fromJSON() pour la persistance Firebase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'pillar': pillar.name,
      'completed': completed,
      'note': note,
      'rating': rating,
      'dueDate': dueDate?.toIso8601String(),
      'time': time,
    };
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'],
      title: json['title'],
      pillar: Pillar.values.firstWhere((p) => p.name == json['pillar']),
      completed: json['completed'] ?? false,
      note: json['note'],
      rating: json['rating'],
      dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate']) : null,
      time: json['time'],
    );
  }
}

/// Modèle pour une note créée avec le contexte de la tâche
class TaskNoteWithContext {
  final String id;
  final String taskId;
  final String taskTitle;
  final Pillar taskPillar;
  final String content;
  final DateTime createdAt;

  TaskNoteWithContext({
    required this.id,
    required this.taskId,
    required this.taskTitle,
    required this.taskPillar,
    required this.content,
    required this.createdAt,
  });
}

/// Modèle pour un message de chat (onboarding ou ajout d'objectif)
class ChatMessage {
  final String id;
  final String text;
  final bool isUser; // true si message de l'utilisateur, false si Uly
  final DateTime timestamp;

  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// Modèle pour les statistiques de progression
class PillarStats {
  final Pillar pillar;
  final int totalTasks;
  final int completedTasks;

  PillarStats({
    required this.pillar,
    required this.totalTasks,
    required this.completedTasks,
  });

  double get progress => totalTasks > 0 ? completedTasks / totalTasks : 0.0;
}

/// Modèle pour une recommandation de découverte
class Recommendation {
  final String id;
  final String title;
  final String description;
  final String category;
  final String icon;
  final String? duration;
  final String? location;
  final String type; // 'event', 'article', 'video', 'podcast'
  final String? url;
  final String? thumbnail;
  final int radarLevel;

  Recommendation({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
    this.duration,
    this.location,
    required this.type,
    this.url,
    this.thumbnail,
    this.radarLevel = 2,
  });

  /// Builds a [Recommendation] from a Firestore discovery_feed document.
  ///
  /// Why a factory here: isolates the Firestore field mapping and the
  /// icon/category derivation from both the service layer and the UI.
  factory Recommendation.fromFirestore(String docId, Map<String, dynamic> data) {
    final mediaType = (data['media_type'] as String?) ?? 'article';
    final pillar = (data['pillar'] as String?) ?? '';

    // Icon mapping — visual cue for content type
    final icon = switch (mediaType) {
      'article' => '📰',
      'video'   => '▶️',
      'event'   => '🎟️',
      'podcast' => '🎧',
      _         => '📌',
    };

    // Category mapping — drives UI filter chips
    final category = switch (true) {
      _ when pillar == 'vitalite'             => 'Bien-être',
      _ when mediaType == 'event'             => 'Art & Culture',
      _ when pillar == 'accomplissement'      => 'Apprentissage',
      _                                       => 'Découverte',
    };

    return Recommendation(
      id: docId,
      title: (data['title'] as String?) ?? '',
      description: (data['summary'] as String?) ?? '',
      category: category,
      icon: icon,
      type: mediaType,
      url: data['url'] as String?,
      thumbnail: data['thumbnail'] as String?,
      radarLevel: (data['radar_level'] as int?) ?? 2,
    );
  }
}

/// Modèle pour une note quotidienne
class DailyNote {
  final String id;
  final DateTime date;
  final String taskTitle;
  final Pillar pillar;
  final String content;
  final String sentiment; // 'positive', 'neutral', 'challenging'

  DailyNote({
    required this.id,
    required this.date,
    required this.taskTitle,
    required this.pillar,
    required this.content,
    required this.sentiment,
  });

  // TODO: Ajouter toJson/fromJson pour Firebase
}

/// Modèle pour une rétrospective hebdomadaire
class WeeklyRetro {
  final String id;
  final DateTime weekStart;
  final DateTime weekEnd;
  final String summary;
  final String ulyAnalysis;
  final String mood; // 'great', 'good', 'challenging'
  final String recommendation; // 'increase', 'maintain', 'decrease'
  final int completedTasks;
  final int totalTasks;
  final String topPillar;
  final List<String> highlights;

  WeeklyRetro({
    required this.id,
    required this.weekStart,
    required this.weekEnd,
    required this.summary,
    required this.ulyAnalysis,
    required this.mood,
    required this.recommendation,
    required this.completedTasks,
    required this.totalTasks,
    required this.topPillar,
    required this.highlights,
  });

  // TODO: Ajouter toJson/fromJson pour Firebase
}

/// Modèle pour une branche de progression
class ThemeBranch {
  final String id;
  final String name;
  final String icon;
  final int currentValue;
  final int maxValue;
  final String color;

  ThemeBranch({
    required this.id,
    required this.name,
    required this.icon,
    required this.currentValue,
    required this.maxValue,
    required this.color,
  });

  double get progress => maxValue > 0 ? currentValue / maxValue : 0.0;

  // TODO: Ajouter toJson/fromJson pour Firebase
}
