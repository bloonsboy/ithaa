import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/scores_service.dart';
import '../../core/services/discovery_service.dart';
import '../../core/services/theme_service.dart';
import '../../core/services/user_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _showThemeModal = false;

  @override
  Widget build(BuildContext context) {
    final themeService = context.watch<ThemeService>();
    final isDarkTheme = themeService.themeMode == ThemeMode.dark;
    final currentTheme = themeService.themeMode;
    final authService = context.watch<AuthService>();
    final userService = context.watch<UserService>();
    final user = authService.currentUser;
    final firstName = authService.firstName;
    final title = firstName == null || firstName.isEmpty
        ? context.tr('profile_voyageur')
        : '$firstName, ${context.tr('profile_voyageur')}';

    return Stack(
      children: [
        ListView(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.accomplissement, AppColors.accomplissementLight],
                ),
              ),
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDarkTheme 
                            ? Colors.white.withValues(alpha: 0.25)
                            : Colors.black.withValues(alpha: 0.15),
                          border: Border.all(
                            color: isDarkTheme
                              ? Colors.white.withValues(alpha: 0.4)
                              : Colors.black.withValues(alpha: 0.3),
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.person,
                          size: 40,
                          color: isDarkTheme ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: isDarkTheme ? Colors.white : Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (user != null)
                              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                                stream: FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(user.uid)
                                    .snapshots(),
                                builder: (context, snapshot) {
                                  final data = snapshot.data?.data();
                                  final createdAt = data?['createdAt'] as Timestamp?;
                                  final date = createdAt?.toDate();
                                  final label = date == null
                                      ? context.tr('member_since')
                                      : '${context.tr('member_since_date')} ${DateFormat('d MMMM yyyy', userService.preferredLanguage == 'fr' ? 'fr_FR' : 'en_US').format(date)}';
                                  return Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDarkTheme ? Colors.white : Colors.black87,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  );
                                },
                              )
                            else
                              Text(
                                context.tr('member_since'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDarkTheme ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),

            // Quick Stats
            Padding(
              padding: const EdgeInsets.fromLTRB(24.0, 16.0, 24.0, 0),
              child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: user != null
                    ? FirebaseFirestore.instance
                        .collection('users')
                        .doc(user.uid)
                        .collection('profile')
                        .doc('stats')
                        .snapshots()
                    : null,
                builder: (context, snapshot) {
                  if (user == null) return const SizedBox.shrink();
                  
                  final data = snapshot.data?.data() ?? {};
                  final stats = [
                    {
                      'label': context.tr('stat_active_days'),
                      'value': (data['activeDays'] ?? 0).toString(),
                      'icon': '🔥',
                    },
                    {
                      'label': context.tr('stat_objectives'),
                      'value': (data['objectivesCompleted'] ?? 0).toString(),
                      'icon': '✅',
                    },
                    {
                      'label': context.tr('stat_weeks'),
                      'value': (data['consecutiveWeeks'] ?? 0).toString(),
                      'icon': '📅',
                    },
                  ];

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      // Responsive sizing based on screen width
                      final screenWidth = constraints.maxWidth;
                      final containerPadding = screenWidth < 300 ? 10.0 : 14.0;
                      final iconSize = screenWidth < 300 ? 18.0 : 22.0;
                      final valueSize = screenWidth < 300 ? 16.0 : 20.0;
                      final labelSize = screenWidth < 300 ? 8.0 : 10.0;
                      final spacingH = screenWidth < 300 ? 4.0 : 8.0;
                      
                      // Theme-aware colors
                      final statBgColor = isDarkTheme 
                        ? Colors.white.withValues(alpha: 0.15)
                        : Colors.black.withValues(alpha: 0.08);
                      final statBorderColor = isDarkTheme
                        ? Colors.white.withValues(alpha: 0.2)
                        : Colors.black.withValues(alpha: 0.15);
                      final statTextColor = isDarkTheme
                        ? Colors.white
                        : Colors.black87;

                      return Row(
                        children: stats.asMap().entries.map((entry) {
                          final isLast = entry.key == stats.length - 1;
                          return Expanded(
                            child: Container(
                              padding: EdgeInsets.all(containerPadding),
                              margin: EdgeInsets.only(right: isLast ? 0 : spacingH),
                              decoration: BoxDecoration(
                                color: statBgColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: statBorderColor,
                                  width: 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    entry.value['icon'] as String,
                                    style: TextStyle(fontSize: iconSize),
                                  ),
                                  SizedBox(height: containerPadding * 0.4),
                                  Text(
                                    entry.value['value'] as String,
                                    style: TextStyle(
                                      fontSize: valueSize,
                                      fontWeight: FontWeight.bold,
                                      color: statTextColor,
                                    ),
                                  ),
                                  Text(
                                    entry.value['label'] as String,
                                    style: TextStyle(
                                      fontSize: labelSize,
                                      color: statTextColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('settings'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.palette_outlined),
                          title: Text(context.tr('theme')),
                          subtitle: Text(
                            currentTheme == ThemeMode.light
                                ? context.tr('theme_currently_light')
                                : context.tr('theme_currently_dark'),
                          ),
                          onTap: () {
                            setState(() {
                              _showThemeModal = true;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Langue d'Uly ──────────────────────────────────────
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.language),
                      title: Text(context.tr('language')),
                      subtitle: Text(
                        userService.preferredLanguage == 'fr'
                            ? context.tr('language_currently_fr')
                            : context.tr('language_currently_en'),
                      ),
                      trailing: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: userService.preferredLanguage,
                          items: const [
                            DropdownMenuItem(
                              value: 'fr',
                              child: Text('Français 🇫🇷'),
                            ),
                            DropdownMenuItem(
                              value: 'en',
                              child: Text('English 🇬🇧'),
                            ),
                          ],
                          onChanged: (newValue) async {
                            if (newValue != null) {
                              await context
                                  .read<UserService>()
                                  .setPreferredLanguage(newValue);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.exploration, AppColors.explorationLight],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                              child: const Center(
                                child: Text('🌟', style: TextStyle(fontSize: 24)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('uly_guide'),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  context.tr('uly_role'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.tr('uly_description'),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        context.read<AuthService>().signOut();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.logout),
                          const SizedBox(width: 8),
                          Text(context.tr('logout')),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Center(
                    child: Wrap(
                      spacing: 16,
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () async {
                            try {
                              await ScoresService().generateJanuaryMockData();
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(context.tr('dev_generate_success', listen: false)),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error: $e'),
                                  behavior: SnackBarBehavior.floating,
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                          child: Text(
                            context.tr('dev_generate_jan'),
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            try {
                              await DiscoveryService().generateMockDiscoveryForToday();
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(context.tr('dev_gen_discovery_success', listen: false)),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error: $e'),
                                  behavior: SnackBarBehavior.floating,
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                          child: Text(
                            context.tr('dev_gen_discovery'),
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        if (_showThemeModal)
          GestureDetector(
            onTap: () {
              setState(() {
                _showThemeModal = false;
              });
            },
            child: Container(
              color: Colors.black54,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: GestureDetector(
                  onTap: () {}, // Prevent closing when tapping on modal
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('choose_theme'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 24),
                        
                        InkWell(
                          onTap: () async {
                            await themeService.setThemeMode(ThemeMode.light);
                            setState(() {
                              _showThemeModal = false;
                              // TODO: Sauvegarder la préférence
                            });
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: currentTheme == ThemeMode.light
                                    ? AppColors.accent
                                    : Colors.grey,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: const Center(
                                    child: Text('☀️', style: TextStyle(fontSize: 24)),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr('theme_light'),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        context.tr('theme_light_desc'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                if (currentTheme == ThemeMode.light)
                                  const Icon(
                                    Icons.check_circle,
                                    color: AppColors.accent,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        
                        InkWell(
                          onTap: () async {
                            await themeService.setThemeMode(ThemeMode.dark);
                            setState(() {
                              _showThemeModal = false;
                              // TODO: Sauvegarder la préférence
                            });
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: currentTheme == ThemeMode.dark
                                    ? AppColors.accent
                                    : Colors.grey,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade900,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.grey.shade700),
                                  ),
                                  child: const Center(
                                    child: Text('🌙', style: TextStyle(fontSize: 24)),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr('theme_dark'),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        context.tr('theme_dark_desc'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                if (currentTheme == ThemeMode.dark)
                                  const Icon(
                                    Icons.check_circle,
                                    color: AppColors.accent,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () {
                              setState(() {
                                _showThemeModal = false;
                              });
                            },
                            child: Text(context.tr('close')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
