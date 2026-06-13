import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/user_service.dart';
import '../discover/discover_screen.dart';
import '../progress/progress_screen.dart';
import '../today/today_screen.dart';
import '../notes/notes_screen.dart';
import '../profile/profile_screen.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 2;
  final List<int> _pageResets = List<int>.filled(5, 0);

  List<Widget> _buildPages() {
    return [
      KeyedSubtree(
        key: ValueKey('page-0-${_pageResets[0]}'),
        child: const DiscoverScreen(),
      ),
      KeyedSubtree(
        key: ValueKey('page-1-${_pageResets[1]}'),
        child: const ProgressScreen(),
      ),
      KeyedSubtree(
        key: ValueKey('page-2-${_pageResets[2]}'),
        child: const TodayScreen(),
      ),
      KeyedSubtree(
        key: ValueKey('page-3-${_pageResets[3]}'),
        child: const NotesScreen(),
      ),
      KeyedSubtree(
        key: ValueKey('page-4-${_pageResets[4]}'),
        child: const ProfileScreen(),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Watch UserService so labels rebuild when language changes.
    context.watch<UserService>();

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _buildPages(),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
              width: 1,
            ),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              if (index == _currentIndex) {
                _pageResets[index] += 1;
              } else {
                _currentIndex = index;
              }
            });
          },
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          selectedFontSize: 10,
          unselectedFontSize: 10,
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.explore_outlined),
              activeIcon: const Icon(Icons.explore),
              label: context.tr('nav_discover'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.trending_up_outlined),
              activeIcon: const Icon(Icons.trending_up),
              label: context.tr('nav_progress'),
            ),
            BottomNavigationBarItem(
              icon: const Padding(
                padding: EdgeInsets.all(4.0),
                child: Icon(Icons.calendar_today, size: 28),
              ),
              activeIcon: const Padding(
                padding: EdgeInsets.all(4.0),
                child: Icon(Icons.calendar_today, size: 28),
              ),
              label: context.tr('nav_today'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.note_outlined),
              activeIcon: const Icon(Icons.note),
              label: context.tr('nav_notes'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.person_outline),
              activeIcon: const Icon(Icons.person),
              label: context.tr('nav_profile'),
            ),
          ],
        ),
      ),
    );
  }
}
