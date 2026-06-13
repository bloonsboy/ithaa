import 'dart:async';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:intl/intl.dart' show DateFormat;
import '../../config/app_theme.dart';
import '../../core/localization/app_translations.dart';
import '../../core/models/models.dart';
import '../../core/services/scores_service.dart';

String _formatScore(double points) {
  final value = points / 10;
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value.toStringAsFixed(1);
}

class SubCategory {
  final String id;
  final String name;
  final String meaning;
  final double currentPoints;
  final double maxPoints;

  SubCategory({
    required this.id,
    required this.name,
    required this.meaning,
    required this.currentPoints,
    required this.maxPoints,
  });
}

class MonthData {
  final DateTime date;
  final List<SubCategory> accomplissement;
  final List<SubCategory> vitalite;
  final List<SubCategory> exploration;

  MonthData({
    required this.date,
    required this.accomplissement,
    required this.vitalite,
    required this.exploration,
  });

  /// Formatted label using the user's locale (e.g., "January 2026" or "Janvier 2026").
  String formattedLabel(String locale) {
    final loc = locale == 'fr' ? 'fr_FR' : 'en_US';
    final raw = DateFormat.yMMMM(loc).format(date);
    // Capitalize first letter.
    return raw[0].toUpperCase() + raw.substring(1);
  }
}

class PillarData {
  final Pillar id;
  final String name;
  final String god;
  final String description;
  final Color color;
  final int currentLevel;
  final int totalLevels;
  final int streak;

  PillarData({
    required this.id,
    required this.name,
    required this.god,
    required this.description,
    required this.color,
    required this.currentLevel,
    required this.totalLevels,
    required this.streak,
  });
}

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen>
    with SingleTickerProviderStateMixin {
  Pillar? _selectedPillar;
  int _selectedMonth = 1; // ignore: prefer_final_fields
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  final ScoresService _scoresService = ScoresService();
  Map<Pillar, PillarMonthScore> _monthScores = {};
  StreamSubscription<Map<Pillar, PillarMonthScore>>? _scoresSub;

  // ── Comparison state ──
  List<String> _availableMonths = [];
  String? _comparedMonthKey;
  Map<Pillar, PillarMonthScore> _comparedMonthScores = {};
  StreamSubscription<Map<Pillar, PillarMonthScore>>? _comparedSub;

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

  DateTime _getSelectedMonthDate() {
    return DateTime(2026, _selectedMonth + 1);
  }

  final List<PillarData> _pillarsData = [
    PillarData(
      id: Pillar.accomplissement,
      name: 'Accomplissement',
      god: 'Athéna',
      description: 'Déesse de la sagesse et de la stratégie',
      color: AppColors.accomplissement,
      currentLevel: 3,
      totalLevels: 7,
      streak: 5,
    ),
    PillarData(
      id: Pillar.vitalite,
      name: 'Vitalité',
      god: 'Apollon',
      description: 'Dieu de la lumière et de la santé',
      color: AppColors.vitalite,
      currentLevel: 4,
      totalLevels: 7,
      streak: 12,
    ),
    PillarData(
      id: Pillar.exploration,
      name: 'Exploration',
      god: 'Hermès',
      description: 'Messager des dieux et guide des voyageurs',
      color: AppColors.exploration,
      currentLevel: 2,
      totalLevels: 7,
      streak: 3,
    ),
  ];

  final List<MonthData> _monthsData = [
    MonthData(
      date: DateTime(2026, 1),
      accomplissement: [
        SubCategory(id: 'expertise', name: 'Expertise', meaning: 'Hard Skills, Maitrise métier', currentPoints: 70, maxPoints: 100),
        SubCategory(id: 'vision', name: 'Vision', meaning: 'Stratégie, capacité à voir loin', currentPoints: 55, maxPoints: 100),
        SubCategory(id: 'efficacite', name: 'Efficacité', meaning: 'Productivité, capacité à livrer', currentPoints: 62, maxPoints: 100),
        SubCategory(id: 'reseau', name: 'Réseau', meaning: 'Influence, connexions', currentPoints: 48, maxPoints: 100),
        SubCategory(id: 'apprentissage', name: 'Apprentissage', meaning: 'Capacité à apprendre et à évoluer', currentPoints: 66, maxPoints: 100),
      ],
      vitalite: [
        SubCategory(id: 'physique', name: 'Physique', meaning: 'Énergie, cardio, force', currentPoints: 66, maxPoints: 100),
        SubCategory(id: 'mental', name: 'Mental', meaning: 'Gestion du stress', currentPoints: 50, maxPoints: 100),
        SubCategory(id: 'recuperation', name: 'Récupération', meaning: 'Sommeil, repos', currentPoints: 46, maxPoints: 100),
        SubCategory(id: 'discipline', name: 'Discipline', meaning: 'Tenue des habitudes', currentPoints: 58, maxPoints: 100),
        SubCategory(id: 'equilibre', name: 'Équilibre', meaning: 'Alignement personnel', currentPoints: 54, maxPoints: 100),
      ],
      exploration: [
        SubCategory(id: 'curiosite', name: 'Curiosité', meaning: 'Envie d’apprendre hors métier', currentPoints: 60, maxPoints: 100),
        SubCategory(id: 'creativite', name: 'Créativité', meaning: 'Pratique artistique ou maker', currentPoints: 58, maxPoints: 100),
        SubCategory(id: 'culture', name: 'Culture', meaning: 'Ouverture intellectuelle', currentPoints: 62, maxPoints: 100),
        SubCategory(id: 'aventure', name: 'Aventure', meaning: 'Sortie de sa zone de confort', currentPoints: 45, maxPoints: 100),
        SubCategory(id: 'social', name: 'Social', meaning: 'Rencontre hors cercle pro', currentPoints: 56, maxPoints: 100),
      ],
    ),
    MonthData(
      date: DateTime(2026, 2),
      accomplissement: [
        SubCategory(id: 'expertise', name: 'Expertise', meaning: 'Hard Skills, Maitrise métier', currentPoints: 82, maxPoints: 100),
        SubCategory(id: 'vision', name: 'Vision', meaning: 'Stratégie, capacité à voir loin', currentPoints: 68, maxPoints: 100),
        SubCategory(id: 'efficacite', name: 'Efficacité', meaning: 'Productivité, capacité à livrer', currentPoints: 75, maxPoints: 100),
        SubCategory(id: 'reseau', name: 'Réseau', meaning: 'Influence, connexions', currentPoints: 60, maxPoints: 100),
        SubCategory(id: 'apprentissage', name: 'Apprentissage', meaning: 'Capacité à apprendre et à évoluer', currentPoints: 70, maxPoints: 100),
      ],
      vitalite: [
        SubCategory(id: 'physique', name: 'Physique', meaning: 'Énergie, cardio, force', currentPoints: 74, maxPoints: 100),
        SubCategory(id: 'mental', name: 'Mental', meaning: 'Gestion du stress', currentPoints: 58, maxPoints: 100),
        SubCategory(id: 'recuperation', name: 'Récupération', meaning: 'Sommeil, repos', currentPoints: 52, maxPoints: 100),
        SubCategory(id: 'discipline', name: 'Discipline', meaning: 'Tenue des habitudes', currentPoints: 66, maxPoints: 100),
        SubCategory(id: 'equilibre', name: 'Équilibre', meaning: 'Alignement personnel', currentPoints: 61, maxPoints: 100),
      ],
      exploration: [
        SubCategory(id: 'curiosite', name: 'Curiosité', meaning: 'Envie d’apprendre hors métier', currentPoints: 72, maxPoints: 100),
        SubCategory(id: 'creativite', name: 'Créativité', meaning: 'Pratique artistique ou maker', currentPoints: 64, maxPoints: 100),
        SubCategory(id: 'culture', name: 'Culture', meaning: 'Ouverture intellectuelle', currentPoints: 69, maxPoints: 100),
        SubCategory(id: 'aventure', name: 'Aventure', meaning: 'Sortie de sa zone de confort', currentPoints: 55, maxPoints: 100),
        SubCategory(id: 'social', name: 'Social', meaning: 'Rencontre hors cercle pro', currentPoints: 63, maxPoints: 100),
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
    _watchScores();
    _loadAvailableMonths();
  }

  Future<void> _loadAvailableMonths() async {
    final months = await _scoresService.listAvailableMonths();
    if (!mounted) return;
    setState(() => _availableMonths = months);
  }

  void _watchScores() {
    _scoresSub?.cancel();
    setState(() {
      _monthScores = {};
    });

    _scoresSub = _scoresService.watchMonthScores(_getSelectedMonthDate()).listen(
      (scores) {
        if (!mounted) return;
        setState(() {
          _monthScores = scores;
        });
      },
    );
  }

  @override
  void dispose() {
    _scoresSub?.cancel();
    _comparedSub?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  /// Subscribe to a specific compared month's scores.
  void _watchComparedMonth(String monthKey) {
    _comparedSub?.cancel();
    final parts = monthKey.split('-');
    final date = DateTime(int.parse(parts[0]), int.parse(parts[1]));
    _comparedSub = _scoresService.watchMonthScores(date).listen((scores) {
      if (!mounted) return;
      setState(() => _comparedMonthScores = scores);
    });
  }

  /// Clear comparison state.
  void _clearComparison() {
    _comparedSub?.cancel();
    setState(() {
      _comparedMonthKey = null;
      _comparedMonthScores = {};
    });
  }

  /// Get compared-month subcategories for a pillar as normalized doubles.
  List<double>? _getHistoricalValues(Pillar pillar, int branchCount) {
    if (_comparedMonthKey == null) return null;
    final monthScore = _comparedMonthScores[pillar];
    if (monthScore == null) return null;
    final subs = monthScore.subcategories;
    if (subs.isEmpty) return null;
    return subs.map((s) => s.points / s.maxPoints).toList();
  }

  List<SubCategory> _getBranchesForPillar(Pillar pillar) {
    return _subCategoriesFromScores(_monthScores, pillar);
  }



  List<SubCategory> _subCategoriesFromScores(
    Map<Pillar, PillarMonthScore> scores,
    Pillar pillar,
  ) {
    final monthScore = scores[pillar];
    if (monthScore == null) return const <SubCategory>[];
    return monthScore.subcategories
        .map((sub) => SubCategory(
              id: sub.id,
              name: sub.name,
              meaning: sub.meaning,
              currentPoints: sub.points,
              maxPoints: sub.maxPoints,
            ))
        .toList();
  }




  void _showBranchMeaning(SubCategory branch) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(context.tr('sub_${branch.id}', listen: false)),
          content: Text('(${context.tr('meaning_${branch.id}', listen: false)})'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  Map<String, double> _getResponsiveSizes(double screenWidth) {
    if (screenWidth < 350) {
      return {
        'heading1': 18.0,     // Main heading
        'heading2': 14.0,     // Section title
        'subheading': 12.0,   // Sub titles
        'body': 12.0,         // Normal text
        'small': 10.0,        // Small text
        'cardTitle': 16.0,    // Card titles
      };
    } else if (screenWidth < 600) {
      return {
        'heading1': 20.0,
        'heading2': 16.0,
        'subheading': 14.0,
        'body': 14.0,
        'small': 12.0,
        'cardTitle': 18.0,
      };
    } else {
      return {
        'heading1': 24.0,
        'heading2': 18.0,
        'subheading': 16.0,
        'body': 16.0,
        'small': 14.0,
        'cardTitle': 20.0,
      };
    }
  }

  Color _getBorderColor(bool isDarkTheme) {
    return isDarkTheme ? Colors.grey.shade800 : Colors.grey.shade200;
  }



  @override
  Widget build(BuildContext context) {
    if (_selectedPillar != null) {
      return _buildDetailedView(context);
    }
    return _buildMainView(context);
  }

  Widget _buildMainView(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final sizes = _getResponsiveSizes(screenWidth);
    return Scaffold(
      backgroundColor: isDarkTheme ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            _buildMainHeader(sizes),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: _pillarsData.asMap().entries.map((entry) {
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: entry.key < _pillarsData.length - 1 ? 24 : 0,
                      ),
                      child: _buildPillarCard(entry.value, entry.key, sizes),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainHeader(Map<String, double> sizes) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.exploration, AppColors.explorationLight],
        ),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('progress_title'),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ) ?? TextStyle(
                  fontSize: sizes['heading1'],
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('progress_subtitle'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.black.withValues(alpha: 0.8),
                ) ?? TextStyle(
                  fontSize: sizes['body'],
                  color: Colors.black.withValues(alpha: 0.8),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillarCard(PillarData pillar, int index, Map<String, double> sizes) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 500 + (index * 150)),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - value)),
            child: child,
          ),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() {
              _selectedPillar = pillar.id;
              _animationController.reset();
              _animationController.forward();
            });
          },
          borderRadius: BorderRadius.circular(24),
          child: Container(
            decoration: BoxDecoration(
              color: _getPillarColor(pillar.id),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: _getPillarColor(pillar.id).withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(
                      _pillarAsset(
                        pillar.id,
                        isLightTheme: Theme.of(context).brightness == Brightness.light,
                      ),
                      width: 40,
                      height: 40,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(pillar.id.name),
                            style: TextStyle(
                              fontSize: sizes['cardTitle'],
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                          Text(
                            context.tr('god_${pillar.id.name}'),
                            style: TextStyle(
                              fontSize: sizes['subheading'],
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          context.tr('progress_points'),
                          style: TextStyle(
                            fontSize: sizes['small'],
                            color: Colors.black54,
                          ),
                        ),
                        Text(
                          _monthScores[pillar.id]?.totalPoints.toStringAsFixed(0) ?? '0',
                          style: TextStyle(
                            fontSize: sizes['heading1'],
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    context.tr('progress_tap_details'),
                    style: TextStyle(
                      fontSize: sizes['subheading'],
                      color: Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailedView(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final pillar = _pillarsData.firstWhere((p) => p.id == _selectedPillar);
    final branches = _getBranchesForPillar(pillar.id);
    final hasCurrentMonthData = branches.isNotEmpty;
    final historicalValues = _getHistoricalValues(pillar.id, branches.length);

    return Scaffold(
      backgroundColor: isDarkTheme ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            _buildDetailedHeader(pillar),
            _buildCurrentMonthHeader(isDarkTheme),
            if (_availableMonths.length > 1)
              _buildCompareHistoryButton(isDarkTheme),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (hasCurrentMonthData)
                      _buildRadarChart(pillar, branches, historicalValues, isDarkTheme)
                    else
                      _buildNoPreviousDataMessage(pillar),
                    if (_comparedMonthKey != null)
                      _buildComparisonLegend(isDarkTheme),
                    const SizedBox(height: 24),
                    _buildBranchesList(pillar, branches, isDarkTheme),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailedHeader(PillarData pillar) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            pillar.color,
            pillar.color.withValues(alpha: 0.8),
          ],
        ),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _selectedPillar = null),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.chevron_left, color: Colors.white),
                const SizedBox(width: 4),
                Text(
                  context.tr('progress_back'),
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Image.asset(
                _pillarAsset(
                  pillar.id,
                  isLightTheme: Theme.of(context).brightness == Brightness.light,
                ),
                width: 48,
                height: 48,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(pillar.id.name),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '${context.tr('god_${pillar.id.name}')} - ${context.tr('god_${pillar.id.name}_desc')}',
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
        ],
      ),
    );
  }

  Widget _buildNoPreviousDataMessage(PillarData pillar) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: pillar.color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: pillar.color.withValues(alpha: 0.3)),
        ),
        padding: const EdgeInsets.all(20),
        child: Text(
          context.tr('progress_started'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }

  /// Current month label displayed above the radar.
  Widget _buildCurrentMonthHeader(bool isDarkTheme) {
    final lang = context.tr('nav_today') == 'Today' ? 'en' : 'fr';
    final currentMonth = _monthsData[_selectedMonth];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Text(
        currentMonth.formattedLabel(lang),
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: isDarkTheme ? Colors.white : Colors.black87,
        ),
      ),
    );
  }

  /// Single button that opens a comparison bottom sheet.
  Widget _buildCompareHistoryButton(bool isDarkTheme) {
    final isActive = _comparedMonthKey != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: FilledButton.tonal(
        onPressed: () => isActive ? _clearComparison() : _showCompareModal(),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isActive ? Icons.close : Icons.compare_arrows, size: 20),
            const SizedBox(width: 10),
            Text(
              context.tr('compare_history'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  void _showCompareModal() {
    final lang = context.tr('nav_today', listen: false) == 'Today' ? 'en' : 'fr';
    final loc = lang == 'fr' ? 'fr_FR' : 'en_US';
    final currentKey = _monthKey(_getSelectedMonthDate());
    final otherMonths = _availableMonths.where((m) => m != currentKey).toList();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('compare_select_month', listen: false),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...otherMonths.map((monthKey) {
                final parts = monthKey.split('-');
                final date = DateTime(int.parse(parts[0]), int.parse(parts[1]));
                final raw = DateFormat.yMMMM(loc).format(date);
                final label = raw[0].toUpperCase() + raw.substring(1);
                final isSelected = _comparedMonthKey == monthKey;
                return ListTile(
                  leading: Icon(
                    Icons.calendar_month,
                    color: isSelected ? AppColors.exploration : Colors.grey,
                  ),
                  title: Text(
                    label,
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(Icons.check_circle, color: AppColors.exploration)
                      : null,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    setState(() => _comparedMonthKey = monthKey);
                    _watchComparedMonth(monthKey);
                    _animationController.reset();
                    _animationController.forward();
                  },
                );
              }),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  /// Format month key (e.g. '2026-02').
  String _monthKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}';
  }

  /// Formatted label for a month key using the current locale.
  String _formattedMonthLabel(String monthKey) {
    final lang = context.tr('nav_today', listen: false) == 'Today' ? 'en' : 'fr';
    final loc = lang == 'fr' ? 'fr_FR' : 'en_US';
    final parts = monthKey.split('-');
    final date = DateTime(int.parse(parts[0]), int.parse(parts[1]));
    final raw = DateFormat.yMMMM(loc).format(date);
    return raw[0].toUpperCase() + raw.substring(1);
  }

  /// Legend row comparing current and historical months.
  Widget _buildComparisonLegend(bool isDarkTheme) {
    final currentKey = _monthKey(_getSelectedMonthDate());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 12, height: 12,
            decoration: BoxDecoration(
              color: _getPillarColor(_selectedPillar!),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _formattedMonthLabel(currentKey),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDarkTheme ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(width: 24),
          Container(
            width: 12, height: 12,
            decoration: BoxDecoration(
              border: Border.all(
                color: isDarkTheme ? Colors.white54 : Colors.grey.shade500,
                width: 2,
              ),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _formattedMonthLabel(_comparedMonthKey!),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDarkTheme ? Colors.white70 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRadarChart(
    PillarData pillar,
    List<SubCategory> branches,
    List<double>? historicalValues,
    bool isDarkTheme,
  ) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = math.min(constraints.maxWidth, 360.0);
            return SizedBox(
              height: size,
              width: size,
              child: AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  final center = Offset(size / 2, size / 2);
                  final maxRadius = size / 2 - 60;

                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          size: Size(size, size),
                          painter: RadarChartPainter(
                            branches: branches,
                            translatedLabels: branches.map((b) => context.tr('sub_${b.id}')).toList(),
                            color: pillar.color,
                            animation: _animationController,
                            isDarkTheme: isDarkTheme,
                            historicalValues: historicalValues,
                          ),
                        ),
                      ),
                      ...branches.asMap().entries.map((entry) {
                        final index = entry.key;
                        final branch = entry.value;
                        final angle = (index * 2 * math.pi / branches.length) - math.pi / 2;
                        final value = branch.currentPoints / branch.maxPoints;
                        final radius = maxRadius * value * _animationController.value;
                        final x = center.dx + radius * math.cos(angle);
                        final y = center.dy + radius * math.sin(angle);

                        return Positioned(
                          left: x - 22,
                          top: y - 22,
                          child: GestureDetector(
                            onTap: () => _showBranchMeaning(branch),
                            child: Container(
                              width: 44,
                              height: 44,
                              color: Colors.transparent,
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBranchesList(PillarData pillar, List<SubCategory> branches, bool isDarkTheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('progress_category_details'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: isDarkTheme ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          ...branches.asMap().entries.map((entry) {
            final index = entry.key;
            final branch = entry.value;
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 300 + (index * 100)),
              builder: (context, value, child) {
                return Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(-20 * (1 - value), 0),
                    child: child,
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDarkTheme ? AppColors.cardDark : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _getBorderColor(isDarkTheme)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('sub_${branch.id}'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isDarkTheme ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: branch.currentPoints / branch.maxPoints),
                              duration: Duration(milliseconds: 800 + (index * 100)),
                              curve: Curves.easeOut,
                              builder: (context, value, child) {
                                return LinearProgressIndicator(
                                  value: value,
                                  backgroundColor: isDarkTheme ? Colors.grey[800] : Colors.grey[200],
                                  valueColor: AlwaysStoppedAnimation<Color>(pillar.color),
                                  minHeight: 8,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '${_formatScore(branch.currentPoints)}/10',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: pillar.color,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class RadarChartPainter extends CustomPainter {
  final List<SubCategory> branches;
  final List<String> translatedLabels;
  final Color color;
  final Animation<double> animation;
  final bool isDarkTheme;
  final List<double>? historicalValues;

  RadarChartPainter({
    required this.branches,
    required this.translatedLabels,
    required this.color,
    required this.animation,
    required this.isDarkTheme,
    this.historicalValues,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2 - 80;
    final numBranches = branches.length;

    // ── Grid circles ──
    final circlePaint = Paint()
      ..color = isDarkTheme ? Colors.grey.shade700 : Colors.grey.shade300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int i = 1; i <= 5; i++) {
      canvas.drawCircle(center, maxRadius * i / 5, circlePaint);
    }

    // ── Axis lines ──
    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.1)
      ..strokeWidth = 1;

    for (int i = 0; i < numBranches; i++) {
      final angle = (i * 2 * math.pi / numBranches) - math.pi / 2;
      final end = Offset(
        center.dx + maxRadius * math.cos(angle),
        center.dy + maxRadius * math.sin(angle),
      );
      canvas.drawLine(center, end, linePaint);
    }

    // ── Historical polygon (dashed, semi-transparent) ──
    final hv = historicalValues;
    if (hv != null && hv.length == numBranches) {
      final histPath = Path();
      for (int i = 0; i < numBranches; i++) {
        final angle = (i * 2 * math.pi / numBranches) - math.pi / 2;
        final radius = maxRadius * hv[i] * animation.value;
        final point = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        if (i == 0) {
          histPath.moveTo(point.dx, point.dy);
        } else {
          histPath.lineTo(point.dx, point.dy);
        }
      }
      histPath.close();

      // Compute a very dark and highly saturated variant.
      final hsl = HSLColor.fromColor(color);
      final darkColor = hsl
          .withLightness(0.2)
          .withSaturation(1.0)
          .toColor();

      // Fill
      canvas.drawPath(
        histPath,
        Paint()
          ..color = color.withValues(alpha: 0.1)
          ..style = PaintingStyle.fill,
      );

      // Solid stroke
      canvas.drawPath(
        histPath,
        Paint()
          ..color = darkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );
    }

    // ── Current polygon ──
    final path = Path();
    final valuePaint = Paint()
      ..color = color.withValues(alpha: 0.0)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (int i = 0; i < numBranches; i++) {
      final angle = (i * 2 * math.pi / numBranches) - math.pi / 2;
      final value = branches[i].currentPoints / branches[i].maxPoints;
      final radius = maxRadius * value * animation.value;
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );

      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();

    canvas.drawPath(path, valuePaint);
    canvas.drawPath(path, borderPaint);

    // ── Points and labels ──
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    for (int i = 0; i < numBranches; i++) {
      final angle = (i * 2 * math.pi / numBranches) - math.pi / 2;
      final value = branches[i].currentPoints / branches[i].maxPoints;
      final radius = maxRadius * value * animation.value;
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );

      final pointPaint = Paint()..color = color;
      canvas.drawCircle(point, 8, pointPaint);
      canvas.drawCircle(point, 6, Paint()..color = Colors.white);

      final labelRadius = maxRadius + 40;
      final labelPoint = Offset(
        center.dx + labelRadius * math.cos(angle),
        center.dy + labelRadius * math.sin(angle),
      );

      textPainter.text = TextSpan(
        text: translatedLabels[i],
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isDarkTheme ? Colors.white : Colors.black87,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          labelPoint.dx - textPainter.width / 2,
          labelPoint.dy + 5,
        ),
      );

      textPainter.text = TextSpan(
        text: '${_formatScore(branches[i].currentPoints)}/10',
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w500,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          labelPoint.dx - textPainter.width / 2,
          labelPoint.dy + 20,
        ),
      );
    }

    canvas.drawCircle(center, 4, Paint()..color = color);
  }


  @override
  bool shouldRepaint(RadarChartPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.branches != branches ||
        oldDelegate.historicalValues != historicalValues ||
        oldDelegate.translatedLabels != translatedLabels ||
        oldDelegate.color != color;
  }
}
