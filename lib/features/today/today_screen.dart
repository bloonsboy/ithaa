import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import '../../core/localization/app_translations.dart';
import '../../core/models/models.dart';
import '../../config/app_theme.dart';
import '../../config/animated_components.dart';
import '../../core/services/user_service.dart';
import '../focus/focus_screen.dart';
import '../../core/services/actions_service.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> with SingleTickerProviderStateMixin {
  Pillar? _selectedPillar;
  String? _selectedTaskId;
  int _selectedRating = 0;
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  final TextEditingController _noteController = TextEditingController();
  final ActionsService _actionsService = ActionsService();
  StreamSubscription<List<Task>>? _tasksSub;
  List<Task> _tasks = [];
  bool _isLoadingTasks = true;
  String? _tasksError;

  bool _localeReady = false;
  late final DateFormat _dateFormat;
  late final DateFormat _dateFormatEn;

  @override
  void initState() {
    super.initState();
    _dateFormat = DateFormat('EEEE d MMMM', 'fr_FR');
    _dateFormatEn = DateFormat('EEEE, MMMM d', 'en_US');
    initializeDateFormatting('fr_FR', null).then((_) {
      initializeDateFormatting('en_US', null).then((_) {
        if (mounted) {
          setState(() {
            _localeReady = true;
          });
        }
      });
    });

    _subscribeToTasks();
  }
  
  void _subscribeToTasks() {
    _tasksSub?.cancel();
    setState(() {
      _isLoadingTasks = true;
      _tasksError = null;
    });

    _tasksSub = _actionsService.watchTodayTasks().listen(
      (tasks) {
        if (!mounted) return;
        setState(() {
          _tasks = tasks;
          _isLoadingTasks = false;
        });
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _isLoadingTasks = false;
          _tasksError = error.toString();
        });
      },
    );
  }

  @override
  void dispose() {
    _tasksSub?.cancel();
    _noteController.dispose();
    super.dispose();
  }

  PillarStats _getPillarStats(Pillar pillar) {
    final pillarTasks = _tasks.where((t) => t.pillar == pillar).toList();
    final completed = pillarTasks.where((t) => t.completed).length;
    return PillarStats(
      pillar: pillar,
      totalTasks: pillarTasks.length,
      completedTasks: completed,
    );
  }

  Future<void> _toggleTask(String taskId) async {
    final index = _tasks.indexWhere((t) => t.id == taskId);
    if (index == -1) return;

    final nextValue = !_tasks[index].completed;
    setState(() {
      _tasks[index] = _tasks[index].copyWith(completed: nextValue);
    });

    try {
      await _actionsService.updateTaskCompletion(taskId, nextValue);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _tasks[index] = _tasks[index].copyWith(completed: !nextValue);
      });
    }
  }

  Future<void> _saveNote() async {
    if (_selectedTaskId != null && _noteController.text.trim().isNotEmpty) {
      final note = _noteController.text.trim();
      final ratingToSave = _selectedRating > 0 ? _selectedRating : null;
      final index = _tasks.indexWhere((t) => t.id == _selectedTaskId);
      if (index != -1) {
        setState(() {
          _tasks[index] = _tasks[index].copyWith(note: note, rating: ratingToSave);
        });
      }

      try {
        await _actionsService.updateTaskFeedback(
          _selectedTaskId!,
          note,
          rating: ratingToSave,
        );
      } catch (_) {
        // Keep local note in place even if sync fails.
      }

      setState(() {
        _selectedTaskId = null;
        _selectedRating = 0;
        _isListening = false;
        _noteController.clear();
      });
    }
  }

  void _listen(StateSetter setModalState) async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) {
          if (val == 'done' || val == 'notListening') {
            setModalState(() => _isListening = false);
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (val) {
          setModalState(() => _isListening = false);
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (available) {
        setModalState(() => _isListening = true);
        if (mounted) setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) => setModalState(() {
            _noteController.text = val.recognizedWords;
          }),
          localeId: context.read<UserService>().preferredLanguage,
        );
      } else {
        // Mock fallback if STT not available/configured
        setModalState(() {
          final current = _noteController.text;
          _noteController.text = current + (current.isEmpty ? "" : " ") + "(Test vocal simulé)";
        });
      }
    } else {
      setModalState(() => _isListening = false);
      if (mounted) setState(() => _isListening = false);
      _speech.stop();
    }
  }

  Color _getPillarColor(Pillar pillar) {
    switch (pillar) {
      case Pillar.accomplissement:
        return AppColors.accomplissement;
      case Pillar.vitalite:
        return AppColors.vitalite;
      case Pillar.exploration:
        return AppColors.exploration;
    }
  }

  Color _getPillarLightColor(Pillar pillar) {
    switch (pillar) {
      case Pillar.accomplissement:
        return AppColors.accomplissementLight;
      case Pillar.vitalite:
        return AppColors.vitaliteLight;
      case Pillar.exploration:
        return AppColors.explorationLight;
    }
  }

  LinearGradient _getPillarGradient(Pillar pillar) {
    switch (pillar) {
      case Pillar.accomplissement:
        return AppColors.gradientAccomplissement;
      case Pillar.vitalite:
        return AppColors.gradientVitalite;
      case Pillar.exploration:
        return AppColors.gradientExploration;
    }
  }

  Color _darkenColor(Color color, [double amount = 0.2]) {
    final clamped = amount.clamp(0.0, 1.0);
    return Color.lerp(color, Colors.black, clamped) ?? color;
  }

  String _taskTimeLabel(Task task) {
    if (task.time != null && task.time!.trim().isNotEmpty) {
      return task.time!.trim();
    }
    if (task.dueDate != null) {
      return DateFormat('HH:mm').format(task.dueDate!);
    }
    return '';
  }

  String _pillarAsset(Pillar pillar, {required bool isLightTheme}) {
    final themeSuffix = 'white';
    switch (pillar) {
      case Pillar.accomplissement:
        return 'assets/images/accomplishment_$themeSuffix.png';
      case Pillar.vitalite:
        return 'assets/images/vitality_$themeSuffix.png';
      case Pillar.exploration:
        return 'assets/images/exploration_$themeSuffix.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedPillar != null) {
      return _buildPillarDetail(context);
    }
    return _buildMainView(context);
  }

  Widget _buildMainView(BuildContext context) {
    final totalCompleted = _tasks.where((t) => t.completed).length;
    final totalTasks = _tasks.length;
    final globalProgress = totalTasks > 0 ? totalCompleted / totalTasks : 0.0;
    final lang = context.watch<UserService>().preferredLanguage;
    final dateLabel = _localeReady
        ? (lang == 'fr' ? _dateFormat : _dateFormatEn).format(DateTime.now())
        : DateFormat('EEEE d MMMM').format(DateTime.now());

    return ListView(
      children: [
        if (_isLoadingTasks)
          const Padding(
            padding: EdgeInsets.only(left: 24, right: 24, top: 12),
            child: LinearProgressIndicator(minHeight: 4),
          ),
        if (_tasksError != null)
          Padding(
            padding: const EdgeInsets.only(left: 24, right: 24, top: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Text(
                  context.tr('today_loading_error'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('today_title'),
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dateLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const FocusScreen()),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.textPrimaryLight,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined, size: 18),
                        const SizedBox(width: 8),
                        Text(context.tr('today_focus')),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.tr('today_progress'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '$totalCompleted/$totalTasks',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: AppColors.textPrimaryLight,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: globalProgress,
                          minHeight: 8,
                          backgroundColor: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.3),
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            children: Pillar.values.map((pillar) {
              final stats = _getPillarStats(pillar);
              final progress = stats.progress;
              final color = _getPillarColor(pillar);

              return Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedPillar = pillar;
                      });
                    },
                    borderRadius: BorderRadius.circular(24),
                    child: ElevatedGradientCard(
                      gradient: _getPillarGradient(pillar),
                      borderRadius: BorderRadius.circular(24),
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Image.asset(
                                    _pillarAsset(
                                      pillar,
                                      isLightTheme: Theme.of(context).brightness == Brightness.light,
                                    ),
                                    width: 40,
                                    height: 40,
                                    fit: BoxFit.contain,
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr(pillar.name),
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textPrimaryLight,
                                        ),
                                      ),
                                      Text(
                                        context.tr('${pillar.name}_desc'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textPrimaryLight.withValues(alpha: 0.7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              PulseBadge(
                                label: '${stats.completedTasks}/${stats.totalTasks}',
                                color: color,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          
                          // Barre de progression
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 8,
                              backgroundColor: AppColors.textPrimaryLight.withValues(alpha: 0.12),
                              valueColor: AlwaysStoppedAnimation<Color>(_darkenColor(color, 0.55)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              progress > 0
                                  ? '${(progress * 100).round()}% ${context.tr('today_percent_done')}'
                                  : context.tr('today_start_day'),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimaryLight.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildPillarDetail(BuildContext context) {
    final pillar = _selectedPillar!;
    final pillarTasks = _tasks.where((t) => t.pillar == pillar).toList();
    final stats = _getPillarStats(pillar);
    final progress = stats.progress;
    final color = _getPillarColor(pillar);
    final lightColor = _getPillarLightColor(pillar);
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDarkTheme
                  ? [
                      color.withValues(alpha: 0.6),
                      lightColor.withValues(alpha: 0.3),
                    ]
                  : [color, lightColor],
            ),
          ),
          padding: const EdgeInsets.all(24),
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () {
                    setState(() {
                      _selectedPillar = null;
                    });
                  },
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Image.asset(
                      _pillarAsset(
                        pillar,
                        isLightTheme: Theme.of(context).brightness == Brightness.light,
                      ),
                      width: 48,
                      height: 48,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(pillar.name),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            context.tr('${pillar.name}_desc'),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDarkTheme
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${stats.completedTasks} / ${stats.totalTasks} ${context.tr('today_completed')}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '${(progress * 100).round()}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                        backgroundColor: isDarkTheme
                            ? Colors.white.withValues(alpha: 0.15)
                            : Colors.white.withValues(alpha: 0.3),
                          valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        Expanded(
          child: pillarTasks.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.inbox_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        context.tr('today_no_tasks'),
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: pillarTasks.length,
                  itemBuilder: (context, index) {
                    final task = pillarTasks[index];
                    final timeLabel = _taskTimeLabel(task);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Checkbox
                                  InkWell(
                                    onTap: () => _toggleTask(task.id),
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: task.completed ? color : Colors.grey,
                                          width: 2,
                                        ),
                                        color: task.completed ? color : Colors.transparent,
                                      ),
                                      child: task.completed
                                          ? const Icon(
                                              Icons.check,
                                              size: 16,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  
                                  // Task Title and Note
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                task.title,
                                                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                                  decoration: task.completed
                                                      ? TextDecoration.lineThrough
                                                      : null,
                                                  color: task.completed
                                                      ? Theme.of(context).colorScheme.outline
                                                      : null,
                                                ),
                                              ),
                                            ),
                                            if (timeLabel.isNotEmpty) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                timeLabel,
                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                  color: Theme.of(context).colorScheme.outline,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (task.note != null) ...[
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.3),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              '"${task.note}"',
                                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                fontStyle: FontStyle.italic,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  
                                  // Note Button
                                  IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _selectedTaskId = task.id;
                                        _noteController.text = task.note ?? '';
                                        _selectedRating = task.rating ?? 0;
                                        _isListening = false;
                                      });
                                      _showNoteDialog(context);
                                    },
                                    icon: const Icon(Icons.message_outlined),
                                    style: IconButton.styleFrom(
                                      backgroundColor: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.3),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showNoteDialog(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 400;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          left: 24,
          right: 24,
          top: 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with icon and title
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFF6366F1).withValues(alpha: 0.8),
                          Color(0xFF8B5CF6).withValues(alpha: 0.8),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.note_add, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('today_add_note', listen: false),
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: isMobile ? 20 : 24,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr('today_note_subtitle', listen: false),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              
              // TextField with custom styling
              StatefulBuilder(
                builder: (context, setState) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Rating stars
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (index) {
                          return IconButton(
                            icon: Icon(
                              index < _selectedRating ? Icons.star : Icons.star_border,
                              color: Colors.amber,
                              size: 36,
                            ),
                            onPressed: () {
                              setState(() {
                                _selectedRating = index + 1;
                              });
                            },
                          );
                        }),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: isDarkTheme ? Colors.grey.shade700 : Colors.grey.shade300,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          color: Colors.transparent,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: TextField(
                          controller: _noteController,
                          onChanged: (value) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: context.tr('today_note_hint', listen: false),
                            hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: isMobile ? 13 : 14,
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            suffixIcon: IconButton(
                              icon: Icon(_isListening ? Icons.mic : Icons.mic_none),
                              color: _isListening ? Colors.red : Theme.of(context).colorScheme.primary,
                              onPressed: () => _listen(setState),
                            ),
                          ),
                          maxLines: 5,
                          autofocus: true,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontSize: isMobile ? 14 : 15,
                            height: 1.5,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // Character counter
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${_noteController.text.length} ${context.tr('today_chars', listen: false)}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                          if (_noteController.text.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                context.tr('today_ready', listen: false),
                                style: TextStyle(
                                  color: Colors.green[700],
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      // Action buttons with improved styling
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _noteController.clear();
                                this.setState(() {
                                  _selectedTaskId = null;
                                });
                                Navigator.pop(context);
                              },
                              icon: const Icon(Icons.close, size: 18),
                              label: Text(
                                context.tr('today_cancel', listen: false),
                                style: TextStyle(fontSize: isMobile ? 13 : 14),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  vertical: isMobile ? 10 : 12,
                                  horizontal: 12,
                                ),
                                side: BorderSide(
                                  color: isDarkTheme ? Colors.grey.shade700 : Colors.grey.shade300,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _noteController.text.trim().isEmpty
                                  ? null
                                  : () {
                                _saveNote();
                                Navigator.pop(context);
                              },
                              icon: const Icon(Icons.check, size: 18),
                              label: Text(
                                context.tr('today_save', listen: false),
                                style: TextStyle(fontSize: isMobile ? 13 : 14),
                              ),
                              style: FilledButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  vertical: isMobile ? 10 : 12,
                                  horizontal: 12,
                                ),
                                backgroundColor: _noteController.text.trim().isEmpty
                                    ? Colors.grey
                                    : const Color(0xFF6366F1),
                                disabledBackgroundColor: Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
