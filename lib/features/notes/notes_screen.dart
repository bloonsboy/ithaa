import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../core/localization/app_translations.dart';
import '../../core/models/models.dart';
import '../../core/services/actions_service.dart';
import '../../core/services/user_service.dart';

/// Page Notes avec notes de tâches et rétrospectives hebdomadaires
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Pillar? _selectedPillar; // null = tous les piliers
  final ActionsService _actionsService = ActionsService();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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

  String _getPillarLabel(Pillar pillar, BuildContext context) {
    switch (pillar) {
      case Pillar.accomplissement:
        return context.tr('pillar_accomplissement');
      case Pillar.vitalite:
        return context.tr('pillar_vitalite');
      case Pillar.exploration:
        return context.tr('pillar_exploration');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    
    return Column(
      children: [
        // Tab bar
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.accent,
            unselectedLabelColor: Colors.grey,
            indicatorColor: AppColors.accent,
            tabs: [
              Tab(text: context.tr('notes_tab_notes')),
              Tab(text: context.tr('notes_tab_retros')),
            ],
          ),
        ),
        
        // Tab content
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildNotesView(isDarkTheme),
              _buildRetrosView(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotesView(bool isDarkTheme) {
    return Column(
      children: [
        // Filter header
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Pillar filter
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    // "All" button
                    FilterChip(
                      label: Text(context.tr('notes_filter_all')),
                      selected: _selectedPillar == null,
                      onSelected: (selected) {
                        setState(() {
                          _selectedPillar = null;
                        });
                      },
                      backgroundColor: isDarkTheme ? Colors.grey.shade900 : Colors.grey.shade100,
                      selectedColor: AppColors.accent.withValues(alpha: 0.2),
                      labelStyle: TextStyle(
                        color: _selectedPillar == null ? AppColors.accent : Colors.grey,
                        fontWeight: _selectedPillar == null ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(width: 8),
                    
                    // Pillar filters
                    ...Pillar.values.map((pillar) {
                      final isSelected = _selectedPillar == pillar;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(_getPillarLabel(pillar, context)),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedPillar = selected ? pillar : null;
                            });
                          },
                          backgroundColor: isDarkTheme ? Colors.grey.shade900 : Colors.grey.shade100,
                          selectedColor: _getPillarColor(pillar).withValues(alpha: 0.2),
                          labelStyle: TextStyle(
                            color: isSelected ? _getPillarColor(pillar) : Colors.grey,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Notes list
        Expanded(
          child: StreamBuilder<List<TaskNoteWithContext>>(
            stream: _actionsService.watchAllNotes(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.note_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                       Text(
                        context.tr('notes_empty'),
                        style: TextStyle(color: Colors.grey.shade600),
                       ),
                    ],
                  ),
                );
              }

              final notes = snapshot.data!;
              final filteredNotes = _selectedPillar == null
                  ? notes
                  : notes.where((note) => note.taskPillar == _selectedPillar).toList();

              if (filteredNotes.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.note_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                       Text(
                        context.tr('notes_empty_pillar'),
                        style: TextStyle(color: Colors.grey.shade600),
                       ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: filteredNotes.length,
                itemBuilder: (context, index) {
                  final note = filteredNotes[index];
                  final lang = context.read<UserService>().preferredLanguage;
                  final dateFormatted = DateFormat(
                    lang == 'fr' ? 'd MMM yyyy à H:mm' : 'MMM d, yyyy \u2022 h:mm a',
                    lang == 'fr' ? 'fr_FR' : 'en_US',
                  ).format(note.createdAt);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Card(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: _getPillarColor(note.taskPillar),
                              width: 4,
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Task title with pillar badge
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          note.taskTitle,
                                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: _getPillarColor(note.taskPillar).withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            _getPillarLabel(note.taskPillar, context),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: _getPillarColor(note.taskPillar),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              
                              // Note content
                              Text(
                                note.content,
                                style: Theme.of(context).textTheme.bodySmall,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 12),
                              
                              // Date
                              Text(
                                dateFormatted,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRetrosView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.summarize_outlined,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
           Text(
            context.tr('notes_retros_placeholder'),
            style: TextStyle(color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('notes_retros_subtitle'),
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
