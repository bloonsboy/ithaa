import 'dart:async';
import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../core/localization/app_translations.dart';

class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  String _mode = 'focus';
  int _timeLeft = 25 * 60;
  bool _isRunning = false;
  Timer? _timer;
  int _weeklyPomodoros = 0;

  final Map<String, int> _durations = {
    'focus': 25,
    'break': 5,
    'longBreak': 15,
  };

  final List<String> _motivationalQuotes = [
    '« Le commencement est la moitié de tout. » - Pythagore',
    '« Connais-toi toi-même. » - Socrate',
    '« L\'excellence n\'est pas un acte, mais une habitude. » - Aristote',
    '« La difficulté est ce qui rend les choses honorables. » - Épictète',
    '« Un voyage de mille lieues commence toujours par un premier pas. » - Lao Tseu',
  ];

  @override
  void initState() {
    super.initState();
    _timeLeft = _durations[_mode]! * 60;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() {
          if (_timeLeft > 0) {
            _timeLeft--;
          } else {
            _handleTimerComplete();
          }
        });
      });
    }
    setState(() {
      _isRunning = !_isRunning;
    });
  }

  void _handleTimerComplete() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      
      if (_mode == 'focus') {
        _weeklyPomodoros++;
        if (_weeklyPomodoros % 4 == 0) {
          _mode = 'longBreak';
        } else {
          _mode = 'break';
        }
      } else {
        _mode = 'focus';
      }
      
      _timeLeft = _durations[_mode]! * 60;
    });
  }

  void _openTimerSettings() {
    final focusController =
        TextEditingController(text: _durations['focus'].toString());
    final breakController =
        TextEditingController(text: _durations['break'].toString());
    final longBreakController =
        TextEditingController(text: _durations['longBreak'].toString());

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF2A2A2A)
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Personnaliser le chrono',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _buildDurationField(context.tr('focus_work', listen: false), focusController),
              const SizedBox(height: 12),
              _buildDurationField(context.tr('focus_short', listen: false), breakController),
              const SizedBox(height: 12),
              _buildDurationField(context.tr('focus_long', listen: false), longBreakController),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final focus = int.tryParse(focusController.text) ?? 25;
                    final shortBreak = int.tryParse(breakController.text) ?? 5;
                    final longBreak = int.tryParse(longBreakController.text) ?? 15;

                    setState(() {
                      _durations['focus'] = focus.clamp(5, 180);
                      _durations['break'] = shortBreak.clamp(1, 60);
                      _durations['longBreak'] = longBreak.clamp(5, 90);
                      if (!_isRunning) {
                        _timeLeft = _durations[_mode]! * 60;
                      }
                    });

                    Navigator.of(context).pop();
                  },
                  child: Text(context.tr('focus_save', listen: false)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDurationField(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _timeLeft = _durations[_mode]! * 60;
    });
  }

  String _formatTime(int seconds) {
    final mins = (seconds / 60).floor();
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> _getModeConfig(BuildContext context) {
    switch (_mode) {
      case 'focus':
        return {
          'title': context.tr('focus_mode'),
          'subtitle': context.tr('focus_subtitle'),
          'color': AppColors.accomplissement,
          'lightColor': AppColors.accomplissementLight,
        };
      case 'break':
        return {
          'title': context.tr('focus_short_break'),
          'subtitle': context.tr('focus_short_break_sub'),
          'color': AppColors.vitalite,
          'lightColor': AppColors.vitaliteLight,
        };
      case 'longBreak':
      default:
        return {
          'title': context.tr('focus_long_break'),
          'subtitle': context.tr('focus_long_break_sub'),
          'color': AppColors.vitalite,
          'lightColor': AppColors.vitaliteLight,
        };
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _getModeConfig(context);
    final progress = 1 - (_timeLeft / (_durations[_mode]! * 60));
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDarkTheme
                ? [
                    config['color'].withValues(alpha: 0.6),
                    config['lightColor'].withValues(alpha: 0.3),
                  ]
                : [config['color'], config['lightColor']],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 1),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        onPressed: () {
                          _openTimerSettings();
                        },
                        icon: const Icon(Icons.settings_outlined, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Mode indicator
              Column(
                children: [
                  Text(
                    config['title'],
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    config['subtitle'],
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 48),

              // Circular Timer
              SizedBox(
                width: 280,
                height: 280,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 280,
                      height: 280,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 8,
                        backgroundColor: isDarkTheme
                            ? Colors.white.withValues(alpha: 0.15)
                            : Colors.white.withValues(alpha: 0.3),
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    Text(
                      _formatTime(_timeLeft),
                      style: const TextStyle(
                        fontSize: 64,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 48),

              // Control Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      onPressed: _resetTimer,
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      iconSize: 28,
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                  const SizedBox(width: 32),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: IconButton(
                      onPressed: _toggleTimer,
                      icon: Icon(
                        _isRunning ? Icons.pause : Icons.play_arrow,
                        color: config['color'],
                      ),
                      iconSize: 48,
                      padding: const EdgeInsets.all(24),
                    ),
                  ),
                  const SizedBox(width: 32),
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),

              const Spacer(),

              // Motivational Quote
              Padding(
                padding: const EdgeInsets.all(32.0),
                child: Text(
                  _motivationalQuotes[0],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
