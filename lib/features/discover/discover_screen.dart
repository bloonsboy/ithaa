import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/localization/app_translations.dart';
import '../../core/models/models.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/discovery_service.dart';
import '../../core/services/user_service.dart';

/// Page de découverte avec recommandations personnalisées.
///
/// Ecoute en temps réel `users/{uid}/discovery_feed` via [DiscoveryService].
/// Le contenu est populé chaque matin par la Cloud Function generateDailyDiscovery.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String _selectedCategoryKey = 'cat_all';
  int _currentRadarValue = 2;

  /// Translation keys — resolved to display text via `context.tr()`.
  final List<String> _categoryKeys = [
    'cat_all',
    'cat_art',
    'cat_wellness',
    'cat_food',
    'cat_learning',
    'cat_music',
    'cat_discovery',
  ];

  /// Maps translation keys to the category values stored in [Recommendation].
  static const _categoryValueMap = {
    'cat_all': 'Tout',
    'cat_art': 'Art & Culture',
    'cat_wellness': 'Bien-être',
    'cat_food': 'Gastronomie',
    'cat_learning': 'Apprentissage',
    'cat_music': 'Musique',
    'cat_discovery': 'Découverte',
  };

  late final Stream<List<Recommendation>> _feedStream;

  @override
  void initState() {
    super.initState();
    final userId =
        Provider.of<AuthService>(context, listen: false).currentUser!.uid;
    _feedStream = DiscoveryService().getDiscoveryFeed(userId);
    _currentRadarValue =
        Provider.of<UserService>(context, listen: false).discoveryRadar;
  }

  /// Filters recommendations by category key AND current radar level.
  List<Recommendation> _filtered(List<Recommendation> all) {
    var filtered = all.where((r) => r.radarLevel == _currentRadarValue);
    if (_selectedCategoryKey != 'cat_all') {
      final categoryValue = _categoryValueMap[_selectedCategoryKey];
      filtered = filtered.where((r) => r.category == categoryValue);
    }
    return filtered.toList();
  }

  /// Opens the Radar de Découverte bottom sheet.
  ///
  /// Slider changes call `setState` on the parent so the card list behind
  /// the sheet updates live. 'Appliquer' persists the value to Firestore.
  void _showRadarModal(BuildContext context) {
    final radarDescKeys = {
      1: 'radar_desc_1',
      2: 'radar_desc_2',
      3: 'radar_desc_3',
    };

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return Container(
              decoration: BoxDecoration(
                color: Theme.of(sheetCtx).cardColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Title
                  Row(
                    children: [
                      const Icon(Icons.tune, color: AppColors.accent),
                      const SizedBox(width: 10),
                      Text(
                        context.tr('radar_title'),
                        style: Theme.of(sheetCtx).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Slider
                  SliderTheme(
                    data: SliderTheme.of(sheetCtx).copyWith(
                      activeTrackColor: AppColors.accent,
                      thumbColor: AppColors.accent,
                      inactiveTrackColor:
                          AppColors.accent.withValues(alpha: 0.2),
                      overlayColor: AppColors.accent.withValues(alpha: 0.1),
                    ),
                    child: Slider(
                      min: 1,
                      max: 3,
                      divisions: 2,
                      value: _currentRadarValue.toDouble(),
                      onChanged: (v) {
                        final newLevel = v.round();
                        // Update both the sheet UI and the parent card list
                        setSheetState(() {});
                        setState(() => _currentRadarValue = newLevel);
                      },
                    ),
                  ),

                  // Labels row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(context.tr('radar_precision'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      Text(context.tr('radar_balance'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      Text(context.tr('radar_curiosity'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Dynamic description
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      key: ValueKey(_currentRadarValue),
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        context.tr(radarDescKeys[_currentRadarValue] ?? 'radar_desc_2'),
                        style: Theme.of(sheetCtx).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Apply button
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        await context
                            .read<UserService>()
                            .updateDiscoveryRadar(_currentRadarValue);
                        if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                      },
                      child: Text(context.tr('radar_apply')),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Recommendation>>(
      stream: _feedStream,
      builder: (context, snapshot) {
        return ListView(
          children: [
            // ── Hero Section ────────────────────────────────────────────
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.exploration, AppColors.explorationLight],
                ),
              ),
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title + subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('discovery_title'),
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr('discovery_subtitle'),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Radar settings button
                  IconButton(
                    icon: const Icon(Icons.tune, color: Colors.black),
                    tooltip: context.tr('radar_title'),
                    onPressed: () => _showRadarModal(context),
                  ),
                ],
              ),
            ),

            // ── Categories Filter ───────────────────────────────────────
            SizedBox(
              height: 60,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                itemCount: _categoryKeys.length,
                itemBuilder: (context, index) {
                  final key = _categoryKeys[index];
                  final isSelected = key == _selectedCategoryKey;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      label: Text(context.tr(key)),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          _selectedCategoryKey = key;
                        });
                      },
                      backgroundColor: Theme.of(context).cardColor,
                      selectedColor: AppColors.accent,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : null,
                      ),
                    ),
                  );
                },
              ),
            ),

            // ── Recommendations — stream content ────────────────────────
            _buildBody(snapshot),
          ],
        );
      },
    );
  }

  /// Renders the appropriate widget depending on the stream state.
  Widget _buildBody(AsyncSnapshot<List<Recommendation>> snapshot) {
    // Waiting for first emission
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64.0),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.accent),
        ),
      );
    }

    // Stream error
    if (snapshot.hasError) {
      return Padding(
        padding: const EdgeInsets.all(48.0),
        child: Center(
          child: Text(
            context.tr('loading_error'),
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final recommendations = _filtered(snapshot.data ?? []);

    // Empty state — CF hasn't run yet for today
    if (recommendations.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 64.0),
        child: Column(
          children: [
            const Text('🌅', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 20),
            Text(
              context.tr('empty_state'),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: recommendations.map((rec) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () async {
                  if (rec.url == null || rec.url!.isEmpty) return;
                  try {
                    final uri = Uri.parse(rec.url!);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    } else {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(context.tr('url_error', listen: false))),
                      );
                    }
                  } catch (e) {
                    debugPrint('Error launching URL: $e');
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(context.tr('url_error', listen: false))),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Card Content ──────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icon
                          Text(
                            rec.icon,
                            style: const TextStyle(fontSize: 40),
                          ),
                          const SizedBox(width: 16),

                          // Text content
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Badges row
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _badge(
                                      rec.category,
                                      AppColors.accent.withValues(alpha: 0.2),
                                      AppColors.accent,
                                    ),
                                    _typeBadge(rec.type),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Title
                                Text(
                                  rec.title,
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),

                                // Description (mapped from 'summary')
                                Text(
                                  rec.description,
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),

                                // Meta
                                if (rec.duration != null ||
                                    rec.location != null) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 12,
                                    children: [
                                      if (rec.duration != null)
                                        _metaChip(
                                            Icons.access_time, rec.duration!),
                                      if (rec.location != null)
                                        _metaChip(
                                            Icons.location_on, rec.location!),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Private helpers ────────────────────────────────────────────────────

  Widget _badge(String label, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style:
              TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg),
        ),
      );

  Widget _typeBadge(String type) {
    final (labelKey, bg, fg) = switch (type) {
      'event'   => ('type_event',   Colors.blue.withValues(alpha: 0.2), Colors.blue.shade700),
      'article' => ('type_article', Colors.green.withValues(alpha: 0.2), Colors.green.shade700),
      'video'   => ('type_video',   Colors.red.withValues(alpha: 0.2),   Colors.red.shade700),
      'podcast' => ('type_podcast', Colors.orange.withValues(alpha: 0.2), Colors.orange.shade700),
      _         => ('type_default', Colors.grey.withValues(alpha: 0.2),  Colors.grey.shade700),
    };
    return _badge(context.tr(labelKey), bg, fg);
  }

  Widget _metaChip(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
}
