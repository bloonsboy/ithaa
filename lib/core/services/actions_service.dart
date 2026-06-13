import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/models.dart';

class ActionsService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const List<String> _weekdayKeys = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _actionsRef {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid).collection('actions');
  }

  String _weekdayKey(DateTime date) {
    return _weekdayKeys[date.weekday - 1];
  }

  Stream<List<Task>> watchTodayTasks() {
    final ref = _actionsRef;
    if (ref == null) {
      return Stream.value(const <Task>[]);
    }

    final todayKey = _weekdayKey(DateTime.now());

    return ref
        .where('days', arrayContains: todayKey)
        .snapshots()
      .map((snapshot) {
        final tasks = snapshot.docs
          .map((doc) => _taskFromAction(doc.id, doc.data()))
          .toList();
        tasks.sort(_compareTasksByTime);
        return tasks;
      });
  }

  Future<void> updateTaskCompletion(String taskId, bool completed) async {
    final ref = _actionsRef;
    if (ref == null) return;
    await ref.doc(taskId).set({
      'completed': completed,
      'done': completed,
      'completedAt': completed ? FieldValue.serverTimestamp() : null,
    }, SetOptions(merge: true));
  }

  Future<void> updateTaskFeedback(String taskId, String note, {int? rating}) async {
    final ref = _actionsRef;
    if (ref == null) return;
    
    // Get current timestamp
    final timestamp = FieldValue.serverTimestamp();
    
    // Add note to dedicated subcollection for history
    await ref.doc(taskId).collection('notes').add({
      'content': note,
      'createdAt': timestamp,
      'updatedAt': timestamp,
      if (rating != null) 'rating': rating,
    });
    
    // Update main task document with latest note info
    await ref.doc(taskId).set({
      'note': note,
      'noteUpdatedAt': timestamp,
      'noteCount': FieldValue.increment(1),
      if (rating != null) 'rating': rating,
    }, SetOptions(merge: true));
  }

  Stream<List<TaskNoteWithContext>> watchAllNotes() {
    final ref = _actionsRef;
    if (ref == null) {
      return Stream.value(const <TaskNoteWithContext>[]);
    }

    return ref.snapshots().asyncMap((actionsSnapshot) async {
      final allNotes = <TaskNoteWithContext>[];

      for (final actionDoc in actionsSnapshot.docs) {
        final actionData = actionDoc.data();
        final title = (actionData['title'] ?? actionData['name'] ?? actionData['action'] ?? 'Sans titre').toString();
        final pillarValue = (actionData['pillar'] ?? actionData['pillarId'] ?? actionData['category'] ?? '').toString();
        final pillar = _parsePillar(pillarValue) ?? Pillar.accomplissement;

        final notesSnapshot = await ref.doc(actionDoc.id).collection('notes').orderBy('createdAt', descending: true).get();

        for (final noteDoc in notesSnapshot.docs) {
          final noteData = noteDoc.data();
          final content = noteData['content'] as String? ?? '';
          final createdAt = noteData['createdAt'] as Timestamp?;
          
          allNotes.add(TaskNoteWithContext(
            id: noteDoc.id,
            taskId: actionDoc.id,
            taskTitle: title,
            taskPillar: pillar,
            content: content,
            createdAt: createdAt?.toDate() ?? DateTime.now(),
          ));
        }
      }

      allNotes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return allNotes;
    });
  }

  Task _taskFromAction(String id, Map<String, dynamic> data) {
    final title = (data['title'] ?? data['name'] ?? data['action'] ?? 'Sans titre').toString();
    final pillarValue = (data['pillar'] ?? data['pillarId'] ?? data['category'] ?? '').toString();
    final pillar = _parsePillar(pillarValue) ?? Pillar.accomplissement;

    if (_parsePillar(pillarValue) == null && pillarValue.isNotEmpty) {
      debugPrint('ActionsService: Unknown pillar "$pillarValue" for action $id');
    }

    final completed = data['completed'] == true || data['done'] == true;
    final note = data['note']?.toString();
    final rating = data['rating'] as int?;
    final dueDate = _parseDate(data['dueDate'] ?? data['date'] ?? data['start']);
    final time = data['time']?.toString();

    return Task(
      id: id,
      title: title,
      pillar: pillar,
      completed: completed,
      note: note,
      rating: rating,
      dueDate: dueDate,
      time: time,
    );
  }

  int _compareTasksByTime(Task a, Task b) {
    final aMinutes = _timeToMinutes(a.time, a.dueDate);
    final bMinutes = _timeToMinutes(b.time, b.dueDate);

    if (aMinutes != null && bMinutes != null) {
      final compare = aMinutes.compareTo(bMinutes);
      if (compare != 0) return compare;
    } else if (aMinutes != null) {
      return -1;
    } else if (bMinutes != null) {
      return 1;
    }

    final aDate = a.dueDate;
    final bDate = b.dueDate;
    if (aDate != null && bDate != null) {
      final compare = aDate.compareTo(bDate);
      if (compare != 0) return compare;
    } else if (aDate != null) {
      return -1;
    } else if (bDate != null) {
      return 1;
    }

    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  int? _timeToMinutes(String? time, DateTime? dueDate) {
    if (time != null && time.isNotEmpty) {
      final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(time.trim());
      if (match != null) {
        final hours = int.tryParse(match.group(1) ?? '');
        final minutes = int.tryParse(match.group(2) ?? '');
        if (hours != null && minutes != null) {
          return (hours * 60) + minutes;
        }
      }
    }

    if (dueDate != null) {
      return (dueDate.hour * 60) + dueDate.minute;
    }

    return null;
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Pillar? _parsePillar(String value) {
    switch (value.toLowerCase()) {
      case 'accomplissement':
        return Pillar.accomplissement;
      case 'vitalite':
      case 'vitality':
        return Pillar.vitalite;
      case 'exploration':
        return Pillar.exploration;
      default:
        return null;
    }
  }
}
