import 'dart:async' hide Timer;
import 'dart:async' as async show Timer;
import 'dart:convert';
import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const Cubic kElevateSlideCurve = Cubic(0.16, 1, 0.3, 1);
const Cubic kElevatePopCurve = Cubic(0.34, 1.56, 0.64, 1);

enum ProgressAction { backHome, playAgain }

class GameSessionResult {
  const GameSessionResult({
    required this.score,
    this.totalQuestions = 0,
    this.correctAnswers = 0,
    this.wrongAnswers = 0,
    this.speedQpm = 0,
  });

  final int score;
  final int totalQuestions;
  final int correctAnswers;
  final int wrongAnswers;
  final int speedQpm;
}

typedef GamePageBuilder = Widget Function();

const Set<String> kEnabledCategoryIds = {
  'math_reasoning',
  'verbal_intelligence',
  'logical_reasoning',
  'pattern_recognition',
};

class IQCatalog {
  const IQCatalog({
    required this.version,
    required this.domain,
    required this.categories,
  });

  final String version;
  final String domain;
  final List<IQCategory> categories;

  factory IQCatalog.fromJson(Map<String, dynamic> json) {
    final rawCategories = (json['categories'] as List<dynamic>? ?? []);
    return IQCatalog(
      version: json['version'] as String? ?? '',
      domain: json['domain'] as String? ?? '',
      categories: rawCategories
          .map((entry) => IQCategory.fromJson(entry as Map<String, dynamic>))
          .toList(),
    );
  }
}

class IQCategory {
  const IQCategory({
    required this.id,
    required this.title,
    required this.icon,
    required this.subtypes,
  });

  final String id;
  final String title;
  final String icon;
  final List<IQSubtype> subtypes;

  factory IQCategory.fromJson(Map<String, dynamic> json) {
    final rawSubtypes = (json['subtypes'] as List<dynamic>? ?? []);
    return IQCategory(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      icon: json['icon'] as String? ?? '',
      subtypes: rawSubtypes
          .map((entry) => IQSubtype.fromJson(entry as Map<String, dynamic>))
          .toList(),
    );
  }
}

class IQSubtype {
  const IQSubtype({
    required this.id,
    required this.title,
    required this.examples,
  });

  final String id;
  final String title;
  final List<String> examples;

  factory IQSubtype.fromJson(Map<String, dynamic> json) {
    return IQSubtype(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      examples: (json['examples'] as List<dynamic>? ?? [])
          .map((entry) => entry.toString())
          .toList(),
    );
  }
}

Future<IQCatalog> loadIQCatalog() async {
  final jsonString = await rootBundle.loadString('assets/iq_categories.json');
  final catalog = IQCatalog.fromJson(
    jsonDecode(jsonString) as Map<String, dynamic>,
  );
  return IQCatalog(
    version: catalog.version,
    domain: catalog.domain,
    categories: catalog.categories
        .where((category) => kEnabledCategoryIds.contains(category.id))
        .toList(),
  );
}

void main() {
  runApp(const IQGameApp());
}

class IQGameApp extends StatelessWidget {
  const IQGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1F6FEB)),
      useMaterial3: true,
    );

    final gameTextTheme = baseTheme.textTheme.copyWith(
      headlineLarge: baseTheme.textTheme.headlineLarge?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w900,
        letterSpacing: 1.8,
        fontSize: 42,
        shadows: const [
          Shadow(
            color: Color(0x401F6FEB),
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      headlineMedium: baseTheme.textTheme.headlineMedium?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
      ),
      titleLarge: baseTheme.textTheme.titleLarge?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        fontSize: 28,
      ),
      titleMedium: baseTheme.textTheme.titleMedium?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        fontSize: 20,
      ),
      titleSmall: baseTheme.textTheme.titleSmall?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
        fontSize: 17,
      ),
      bodyLarge: baseTheme.textTheme.bodyLarge?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w600,
        letterSpacing: 0.7,
      ),
      bodyMedium: baseTheme.textTheme.bodyMedium?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      ),
      labelLarge: baseTheme.textTheme.labelLarge?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
        fontSize: 16,
      ),
    );

    return MaterialApp(
      title: 'Flutter IQ Game',
      debugShowCheckedModeBanner: false,
      theme: baseTheme.copyWith(
        textTheme: gameTextTheme,
        appBarTheme: baseTheme.appBarTheme.copyWith(
          titleTextStyle: gameTextTheme.titleLarge?.copyWith(fontSize: 30),
          centerTitle: true,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            textStyle: gameTextTheme.labelLarge?.copyWith(fontSize: 18),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          ),
        ),
      ),
      home: const LaunchFlow(),
    );
  }
}

class LaunchFlow extends StatefulWidget {
  const LaunchFlow({super.key});

  @override
  State<LaunchFlow> createState() => _LaunchFlowState();
}

class _LaunchFlowState extends State<LaunchFlow> {
  bool _completedOnboarding = false;

  void _finishOnboarding() {
    setState(() {
      _completedOnboarding = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1).animate(animation),
            child: child,
          ),
        );
      },
      child: _completedOnboarding
          ? const HomePage(key: ValueKey('home'))
          : OnboardingPage(
              key: const ValueKey('onboarding'),
              onDone: _finishOnboarding,
            ),
    );
  }
}

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage>
    with SingleTickerProviderStateMixin {
  final PageController _controller = PageController();
  late final AnimationController _pulseController;
  int _index = 0;

  static const List<({String title, String subtitle, IconData icon})> _slides =
      [
        (
          title: 'Train Smarter',
          subtitle: 'Daily challenges that sharpen memory, logic, and speed.',
          icon: Icons.psychology_alt_rounded,
        ),
        (
          title: 'Track Progress',
          subtitle:
              'See score trends and improve your cognitive stamina over time.',
          icon: Icons.show_chart_rounded,
        ),
        (
          title: 'Compete With Yourself',
          subtitle:
              'Beat your best score every day with short focused sessions.',
          icon: Icons.emoji_events_rounded,
        ),
      ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _nextOrDone() {
    if (_index == _slides.length - 1) {
      widget.onDone();
      return;
    }
    final nextIndex = _index + 1;
    setState(() {
      _index = nextIndex;
    });
    _controller.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF7FAFF), Color(0xFFE9F0FF)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (value) {
                      setState(() {
                        _index = value;
                      });
                    },
                    itemBuilder: (context, i) {
                      final item = _slides[i];
                      final isActive = i == _index;
                      return AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: isActive ? 1 : 0.5,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, child) {
                                  final wave =
                                      sin(
                                        (_pulseController.value * 2 * pi) +
                                            (i * 0.8),
                                      ) *
                                      1.0;
                                  final iconScale = isActive
                                      ? 1 + (wave * 0.03)
                                      : 0.96;
                                  return Transform.translate(
                                    offset: Offset(0, -wave * 4),
                                    child: Transform.scale(
                                      scale: iconScale,
                                      child: child,
                                    ),
                                  );
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 450),
                                  curve: Curves.easeOutBack,
                                  height: isActive ? 150 : 130,
                                  width: isActive ? 150 : 130,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(32),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xFF1F6FEB,
                                        ).withValues(alpha: 0.14),
                                        blurRadius: 22,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    item.icon,
                                    size: 70,
                                    color: const Color(0xFF1F6FEB),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 30),
                              Text(
                                item.title,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                item.subtitle,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (i) {
                    final active = i == _index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      height: 8,
                      width: active ? 30 : 10,
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFF1F6FEB)
                            : Colors.black26,
                        borderRadius: BorderRadius.circular(50),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('onboarding-cta'),
                    onPressed: _nextOrDone,
                    child: Text(
                      _index == _slides.length - 1
                          ? 'Start Training'
                          : 'Continue',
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
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bgController;
  int _sessions = 0;
  int _totalScore = 0;
  int _bestScore = 0;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    super.dispose();
  }

  void _recordScore(int score) {
    setState(() {
      _sessions++;
      _totalScore += score;
      _bestScore = max(_bestScore, score);
    });
  }

  Future<void> _openMode({
    required GamePageBuilder pageBuilder,
    required String modeLabel,
  }) async {
    while (mounted) {
      final result = await Navigator.of(context).push<GameSessionResult>(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => pageBuilder(),
          transitionsBuilder: (_, animation, __, child) {
            final offset =
                Tween<Offset>(
                  begin: const Offset(0.08, 0),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                );
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(position: offset, child: child),
            );
          },
        ),
      );

      if (!mounted || result == null) return;
      _recordScore(result.score);

      final action = await Navigator.of(context).push<ProgressAction>(
        MaterialPageRoute(
          builder: (_) =>
              ProgressSummaryPage(modeLabel: modeLabel, result: result),
        ),
      );

      if (!mounted || action != ProgressAction.playAgain) {
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final avg = _sessions == 0 ? 0 : (_totalScore / _sessions).round();

    return Scaffold(
      appBar: AppBar(title: const Text('IQ Trainer')),
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFF9FBFF), Color(0xFFF2F6FF)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _bgController,
            builder: (context, child) {
              return _AnimatedBackdrop(progress: _bgController.value);
            },
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _DashboardCard(
                sessions: _sessions,
                avgScore: avg,
                bestScore: _bestScore,
              ),
              const SizedBox(height: 14),
              FutureBuilder<IQCatalog>(
                future: loadIQCatalog(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Unable to load IQ categories'),
                      ),
                    );
                  }

                  final catalog = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Choose Category & Subtype',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      ...catalog.categories.map((category) {
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ExpansionTile(
                            leading: Text(
                              category.icon,
                              style: const TextStyle(fontSize: 22),
                            ),
                            title: Text(
                              category.title,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${category.subtypes.length} subtypes',
                            ),
                            children: category.subtypes.map((subtype) {
                              return ListTile(
                                title: Text(subtype.title),
                                subtitle: Text(subtype.examples.join(' • ')),
                                trailing: const Icon(Icons.play_arrow_rounded),
                                onTap: () => _openMode(
                                  pageBuilder: () => SubtypeQuizPage(
                                    categoryTitle: category.title,
                                    subtype: subtype,
                                  ),
                                  modeLabel: subtype.title,
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class IQCategoryMapPage extends StatelessWidget {
  const IQCategoryMapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('IQ Category Map')),
      body: FutureBuilder<IQCatalog>(
        future: loadIQCatalog(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('Unable to load category catalog'));
          }

          final catalog = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _StatChip(label: 'Domain', value: catalog.domain),
                      _StatChip(
                        label: 'Categories',
                        value: '${catalog.categories.length}',
                      ),
                      _StatChip(label: 'Version', value: catalog.version),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ...catalog.categories.map(
                (category) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ExpansionTile(
                    leading: Text(
                      category.icon,
                      style: const TextStyle(fontSize: 22),
                    ),
                    title: Text(
                      category.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text('${category.subtypes.length} subtypes'),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    children: category.subtypes.map((subtype) {
                      return Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.black12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              subtype.title,
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: subtype.examples
                                  .map(
                                    (example) => Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(example),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class SubtypeQuestion {
  const SubtypeQuestion({
    required this.prompt,
    required this.options,
    required this.correctIndex,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
}

class SubtypeQuizPage extends StatefulWidget {
  const SubtypeQuizPage({
    super.key,
    required this.categoryTitle,
    required this.subtype,
  });

  final String categoryTitle;
  final IQSubtype subtype;

  @override
  State<SubtypeQuizPage> createState() => _SubtypeQuizPageState();
}

class _SubtypeQuizPageState extends State<SubtypeQuizPage> {
  static const int _maxQuestions = 5;
  final Random _random = Random();
  late final DateTime _startedAt;

  late SubtypeQuestion _current;
  int _total = 0;
  int _correct = 0;
  int _wrong = 0;
  int _score = 0;
  int _remainingSeconds = 45;
  int _heartsLeft = 5;
  int _timePenaltyTick = 0;
  int _heartPenaltyTick = 0;
  bool _accepting = true;
  bool _done = false;
  String _feedback = 'Select the best answer';
  int _shakeTick = 0;
  int _flyTick = 0;
  String? _flyingNumber;
  bool _showEndSparkle = false;
  async.Timer? _timer;
  async.Timer? _nextTimer;
  async.Timer? _fxTimer1;
  async.Timer? _fxTimer2;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    _current = _generateQuestion(widget.subtype.id, widget.subtype.examples);
    _timer = async.Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _done) return;
      if (_remainingSeconds <= 1) {
        t.cancel();
        _finish();
        return;
      }
      setState(() => _remainingSeconds--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _nextTimer?.cancel();
    _fxTimer1?.cancel();
    _fxTimer2?.cancel();
    super.dispose();
  }

  void _runWrongShake() {
    SystemSound.play(SystemSoundType.alert);
    setState(() {
      _shakeTick++;
    });
  }

  void _runNumberFly(String value) {
    SystemSound.play(SystemSoundType.click);
    _fxTimer1?.cancel();
    _fxTimer2?.cancel();
    setState(() {
      _flyTick++;
      _flyingNumber = value;
      _showEndSparkle = false;
    });
    _fxTimer1 = async.Timer(const Duration(milliseconds: 620), () {
      if (!mounted) return;
      setState(() {
        _showEndSparkle = true;
      });
    });
    _fxTimer2 = async.Timer(const Duration(milliseconds: 940), () {
      if (!mounted) return;
      setState(() {
        _flyingNumber = null;
        _showEndSparkle = false;
      });
    });
  }

  void _submit(int index) {
    if (!_accepting || _done) return;
    final ok = index == _current.correctIndex;
    final selectedValue = _current.options[index];
    final isNumberSequence = widget.subtype.id == 'number_sequences';
    var runFly = false;
    var runShake = false;

    setState(() {
      _accepting = false;
      _total++;
      if (ok) {
        _correct++;
        _score += 10;
        _feedback = 'Correct';
        if (isNumberSequence) {
          runFly = true;
        }
      } else {
        _wrong++;
        _score = max(0, _score - 5);
        _remainingSeconds = max(0, _remainingSeconds - 5);
        _heartsLeft = max(0, _heartsLeft - 1);
        _timePenaltyTick++;
        _heartPenaltyTick++;
        _feedback = 'Wrong';
        runShake = true;
      }
    });
    if (runFly) {
      _runNumberFly(selectedValue);
    }
    if (runShake) {
      _runWrongShake();
    }

    if (_remainingSeconds == 0 || _heartsLeft == 0) {
      _finish();
      return;
    }
    if (_total >= _maxQuestions) {
      _finish();
      return;
    }

    _nextTimer?.cancel();
    final waitMs = (ok && isNumberSequence) ? 980 : 450;
    _nextTimer = async.Timer(Duration(milliseconds: waitMs), () {
      if (!mounted || _done) return;
      setState(() {
        _current = _generateQuestion(
          widget.subtype.id,
          widget.subtype.examples,
        );
        _accepting = true;
        _feedback = 'Select the best answer';
      });
    });
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    final elapsed = max(1, DateTime.now().difference(_startedAt).inSeconds);
    final speedQpm = ((_total / elapsed) * 60).round();
    Navigator.of(context).pop(
      GameSessionResult(
        score: _score,
        totalQuestions: _total,
        correctAnswers: _correct,
        wrongAnswers: _wrong,
        speedQpm: speedQpm,
      ),
    );
  }

  SubtypeQuestion _generateQuestion(String subtypeId, List<String> examples) {
    switch (subtypeId) {
      case 'number_sequences':
        final a = _random.nextInt(6) + 2;
        final start = _random.nextInt(12) + 3;
        final seq = [start, start + a, start + 2 * a, start + 3 * a];
        final answer = start + 4 * a;
        return _mcq('Find next number: ${seq.join(', ')}, ___', '$answer');
      case 'algebraic_logic':
        final x = _random.nextInt(8) + 2;
        final b = _random.nextInt(6) + 3;
        final rhs = 2 * x + b;
        return _mcq('Solve for x: 2x + $b = $rhs', '$x');
      case 'arithmetic_word_problems':
        final p = (_random.nextInt(5) + 1) * 10;
        final n = (_random.nextInt(6) + 5) * 10;
        final ans = (n * p / 100).round();
        return _mcq('$p% of $n equals?', '$ans');
      case 'vocabulary':
        return _pick(const [
          SubtypeQuestion(
            prompt: 'Select synonym of "brief"',
            options: ['short', 'bright', 'brave', 'broad'],
            correctIndex: 0,
          ),
          SubtypeQuestion(
            prompt: 'Select antonym of "expand"',
            options: ['shrink', 'extend', 'increase', 'amplify'],
            correctIndex: 0,
          ),
        ]);
      case 'analogies':
        return _pick(const [
          SubtypeQuestion(
            prompt: 'Bird : Sky :: Fish : ?',
            options: ['Forest', 'Water', 'Nest', 'Wind'],
            correctIndex: 1,
          ),
          SubtypeQuestion(
            prompt: 'Hand : Glove :: Foot : ?',
            options: ['Sock', 'Hat', 'Ring', 'Belt'],
            correctIndex: 0,
          ),
        ]);
      case 'deductive_logic':
        return _pick(const [
          SubtypeQuestion(
            prompt: 'All A are B. All B are C. Therefore all A are?',
            options: ['A', 'B', 'C', 'None'],
            correctIndex: 2,
          ),
        ]);
      case 'inductive_logic':
        return _pick(const [
          SubtypeQuestion(
            prompt: 'Pattern: 3, 6, 12, 24, ?',
            options: ['36', '42', '48', '50'],
            correctIndex: 2,
          ),
        ]);
      case 'timed_calculations':
        final a = _random.nextInt(35) + 10;
        final b = _random.nextInt(25) + 5;
        return _mcq('Fast calculate: $a + $b = ?', '${a + b}');
      default:
        final base = examples.isEmpty ? 'pattern reasoning' : examples.first;
        return _pick([
          SubtypeQuestion(
            prompt: 'Which option best matches this subtype task: "$base"?',
            options: [
              'Identify the rule',
              'Ignore details',
              'Random guess',
              'Skip context',
            ],
            correctIndex: 0,
          ),
          SubtypeQuestion(
            prompt: 'Best strategy for "${widget.subtype.title}"?',
            options: [
              'Use clues systematically',
              'Answer without reading',
              'Pick longest option',
              'Always choose C',
            ],
            correctIndex: 0,
          ),
        ]);
    }
  }

  SubtypeQuestion _mcq(String prompt, String correct) {
    final opts = <String>{correct};
    while (opts.length < 4) {
      final n = int.tryParse(correct);
      if (n != null) {
        opts.add((n + _random.nextInt(21) - 10).toString());
      } else {
        opts.add('${correct}_alt_${opts.length}');
      }
    }
    final list = opts.toList()..shuffle(_random);
    return SubtypeQuestion(
      prompt: prompt,
      options: list,
      correctIndex: list.indexOf(correct),
    );
  }

  SubtypeQuestion _pick(List<SubtypeQuestion> options) =>
      options[_random.nextInt(options.length)];

  @override
  Widget build(BuildContext context) {
    final displayPrompt = widget.subtype.id == 'number_sequences'
        ? _current.prompt.replaceFirst('___', _flyingNumber ?? '___')
        : _current.prompt;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.subtype.title),
        actions: [TextButton(onPressed: _finish, child: const Text('End'))],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: GameVitalsHeader(
                heartsLeft: _heartsLeft,
                remainingSeconds: _remainingSeconds,
                questionCount: _total,
                maxQuestions: _maxQuestions,
                heartPenaltyTick: _heartPenaltyTick,
                timePenaltyTick: _timePenaltyTick,
                showTimer: widget.categoryTitle != 'Mathematical Reasoning',
              ),
            ),
            const SizedBox(height: 14),
            Text(
              widget.categoryTitle,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: Colors.black54),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Stack(
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TweenAnimationBuilder<double>(
                            key: ValueKey('shake-$_shakeTick'),
                            tween: Tween<double>(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 360),
                            builder: (context, value, child) {
                              final wave =
                                  _shakeTick == 0
                                  ? 0.0
                                  : sin(value * 8 * pi) * (1 - value) * 14;
                              return Transform.translate(
                                offset: Offset(wave, 0),
                                child: child,
                              );
                            },
                            child: Text(
                              displayPrompt,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: List.generate(_current.options.length, (i) {
                              return SizedBox(
                                width: 150,
                                child: FilledButton.tonal(
                                  onPressed: _accepting ? () => _submit(i) : null,
                                  child: Text(_current.options[i]),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 12),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Text(
                              _feedback,
                              key: ValueKey(_feedback),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _feedback == 'Correct'
                                    ? Colors.green
                                    : Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_flyingNumber != null)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey('fly-$_flyTick'),
                              tween: Tween<double>(begin: 0, end: 1),
                              duration: const Duration(milliseconds: 820),
                              curve: Curves.easeInOutCubic,
                              builder: (context, value, child) {
                                return Align(
                                  alignment: Alignment.center,
                                  child: Transform.translate(
                                    offset: Offset(130 * value, 16 + (-110 * value)),
                                    child: Transform.scale(
                                      scale: 1 - (value * 0.2),
                                      child: Opacity(
                                        opacity: 1 - (value * 0.12),
                                        child: child,
                                      ),
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD166),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  _flyingNumber!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_showEndSparkle)
                        const Positioned(
                          top: 96,
                          right: 36,
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            size: 20,
                            color: Color(0xFFFFF1B8),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.sessions,
    required this.avgScore,
    required this.bestScore,
  });

  final int sessions;
  final int avgScore;
  final int bestScore;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _AnimatedCounterChip(label: 'Sessions', value: sessions),
            _AnimatedCounterChip(label: 'Avg Score', value: avgScore),
            _AnimatedCounterChip(label: 'Best', value: bestScore),
          ],
        ),
      ),
    );
  }
}

class ProgressSummaryPage extends StatefulWidget {
  const ProgressSummaryPage({
    super.key,
    required this.modeLabel,
    required this.result,
  });

  final String modeLabel;
  final GameSessionResult result;

  @override
  State<ProgressSummaryPage> createState() => _ProgressSummaryPageState();
}

class _ProgressSummaryPageState extends State<ProgressSummaryPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bgController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = max(1, widget.result.totalQuestions);
    final correctWrongScore =
        ((widget.result.correctAnswers - (widget.result.wrongAnswers * 0.5)) /
                total *
                100)
            .clamp(0, 100);
    final performancePercent = widget.result.totalQuestions > 0
        ? correctWrongScore.round()
        : ((widget.result.score / 300).clamp(0.0, 1.0) * 100).round();
    final normalized = performancePercent / 100;
    final heartsLeft = max(0, 5 - widget.result.wrongAnswers);
    final ratingStars = heartsLeft == 5
        ? 3
        : heartsLeft >= 3
        ? 2
        : 1;
    final ratingLabel = ratingStars == 3
        ? 'Excellent'
        : ratingStars == 2
        ? 'Good'
        : 'Average';

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (context, child) {
                final waveA = sin(_bgController.value * 2 * pi);
                final waveB = cos(_bgController.value * 2 * pi);
                return Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF1A0A2E), Color(0xFF2D1B4E)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 70 + (waveA * 18),
                        right: -30 + (waveB * 18),
                        child: _Blob(
                          size: 170,
                          color: const Color(
                            0xFF667EEA,
                          ).withValues(alpha: 0.22),
                        ),
                      ),
                      Positioned(
                        bottom: 90 + (waveB * 20),
                        left: -40 + (waveA * 16),
                        child: _Blob(
                          size: 200,
                          color: const Color(
                            0xFF764BA2,
                          ).withValues(alpha: 0.20),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${widget.modeLabel} Complete',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Progress Report',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: SizedBox(
                      height: 170,
                      width: 170,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: normalized),
                        duration: const Duration(milliseconds: 1600),
                        curve: kElevateSlideCurve,
                        builder: (context, animated, child) {
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                height: 150,
                                width: 150,
                                child: CircularProgressIndicator(
                                  value: 1,
                                  strokeWidth: 9,
                                  color: Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                              SizedBox(
                                height: 150,
                                width: 150,
                                child: CircularProgressIndicator(
                                  value: animated,
                                  strokeWidth: 9,
                                  strokeCap: StrokeCap.round,
                                  color: const Color(0xFF8EA2FF),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TweenAnimationBuilder<double>(
                                    tween: Tween<double>(
                                      begin: 0,
                                      end: performancePercent.toDouble(),
                                    ),
                                    duration: const Duration(
                                      milliseconds: 1200,
                                    ),
                                    curve: kElevateSlideCurve,
                                    builder: (context, value, child) {
                                      return Text(
                                        value.round().toString(),
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                        ),
                                      );
                                    },
                                  ),
                                  Text(
                                    '%',
                                    style: Theme.of(context).textTheme.titleLarge
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  Text(
                                    'Performance',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: Colors.white60),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _AnimatedRatingStars(ratingStars: ratingStars),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    transitionBuilder: (child, animation) {
                      final slide = Tween<Offset>(
                        begin: const Offset(0, 0.2),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(parent: animation, curve: kElevateSlideCurve),
                      );
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(position: slide, child: child),
                      );
                    },
                    child: Text(
                      ratingLabel,
                      key: ValueKey(ratingLabel),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () =>
                        Navigator.of(context).pop(ProgressAction.playAgain),
                    child: const Text('Play Again'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop(ProgressAction.backHome),
                    child: const Text('Back To Home'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedRatingStars extends StatefulWidget {
  const _AnimatedRatingStars({required this.ratingStars});

  final int ratingStars;

  @override
  State<_AnimatedRatingStars> createState() => _AnimatedRatingStarsState();
}

class _AnimatedRatingStarsState extends State<_AnimatedRatingStars> {
  int _visibleCount = 0;
  final List<bool> _sparkle = [false, false, false];
  final List<async.Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    const initialDelayMs = 1000;
    for (var i = 0; i < 3; i++) {
      _timers.add(
        async.Timer(Duration(milliseconds: initialDelayMs + 180 + (i * 160)), () {
          if (!mounted) return;
          setState(() {
            _visibleCount = i + 1;
            _sparkle[i] = true;
          });
        }),
      );
      _timers.add(
        async.Timer(Duration(milliseconds: initialDelayMs + 420 + (i * 160)), () {
          if (!mounted) return;
          setState(() {
            _sparkle[i] = false;
          });
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        final show = _visibleCount > index;
        final isFilled = index < widget.ratingStars;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 320),
            curve: kElevateSlideCurve,
            offset: show ? Offset.zero : const Offset(0, -0.9),
            child: AnimatedScale(
              duration: const Duration(milliseconds: 320),
              curve: kElevatePopCurve,
              scale: show ? 1 : 1.65,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 240),
                opacity: show ? 1 : 0,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      isFilled ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 38,
                      color: isFilled
                          ? const Color(0xFFFFD166)
                          : Colors.white.withValues(alpha: 0.40),
                    ),
                    Positioned(
                      top: -10,
                      right: -8,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 220),
                        curve: kElevatePopCurve,
                        scale: _sparkle[index] ? 1 : 0.2,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: _sparkle[index] ? 1 : 0,
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                            color: Color(0xFFFFF1B8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _AnimatedCounterChip extends StatelessWidget {
  const _AnimatedCounterChip({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        TweenAnimationBuilder<double>(
          key: ValueKey('$label-$value'),
          tween: Tween<double>(begin: 0, end: value.toDouble()),
          duration: const Duration(milliseconds: 650),
          curve: kElevateSlideCurve,
          builder: (context, animated, child) {
            return Text(
              animated.round().toString(),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            );
          },
        ),
      ],
    );
  }
}

class _AnimatedBackdrop extends StatelessWidget {
  const _AnimatedBackdrop({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final waveA = sin(progress * 2 * pi);
    final waveB = cos(progress * 2 * pi);

    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: 50 + (waveA * 18),
            right: -20 + (waveB * 20),
            child: _Blob(
              size: 170,
              color: const Color(0xFF1F6FEB).withValues(alpha: 0.09),
            ),
          ),
          Positioned(
            top: 290 + (waveB * 20),
            left: -40 + (waveA * 15),
            child: _Blob(
              size: 210,
              color: const Color(0xFF059669).withValues(alpha: 0.07),
            ),
          ),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

class _ModeCard extends StatefulWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.delay,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final int delay;
  final VoidCallback onTap;

  @override
  State<_ModeCard> createState() => _ModeCardState();
}

class _ModeCardState extends State<_ModeCard> {
  bool _visible = false;
  bool _hovering = false;
  bool _pressed = false;
  async.Timer? _revealTimer;

  @override
  void initState() {
    super.initState();
    _revealTimer = async.Timer(Duration(milliseconds: widget.delay), () {
      if (!mounted) return;
      setState(() {
        _visible = true;
      });
    });
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.98 : (_hovering ? 1.02 : 1.0);

    return AnimatedSlide(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      offset: _visible ? Offset.zero : const Offset(0.08, 0.08),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 320),
        opacity: _visible ? 1 : 0,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          scale: scale,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovering = true),
            onExit: (_) => setState(() => _hovering = false),
            child: Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: widget.onTap,
                onHighlightChanged: (value) {
                  if (!mounted) return;
                  setState(() {
                    _pressed = value;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        height: 48,
                        width: 48,
                        decoration: BoxDecoration(
                          color: widget.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(widget.icon, color: widget.color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.subtitle,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.black54),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MathSpeedGamePage extends StatefulWidget {
  const MathSpeedGamePage({super.key});

  @override
  State<MathSpeedGamePage> createState() => _MathSpeedGamePageState();
}

class _MathSpeedGamePageState extends State<MathSpeedGamePage>
    with SingleTickerProviderStateMixin {
  static const int _maxQuestions = 5;
  final Random _random = Random();
  late final AnimationController _bgController;

  int _left = 0;
  int _right = 0;
  String _operator = '+';
  int _correctAnswer = 0;
  List<int> _options = [];
  int _questionKey = 0;
  bool _acceptingInput = true;

  int _score = 0;
  int _questionIndex = 0;
  int _correctCount = 0;
  int _remainingSeconds = 45;
  int _heartsLeft = 5;
  int _timePenaltyTick = 0;
  int _heartPenaltyTick = 0;

  bool _isGameOver = false;
  bool _sessionSubmitted = false;
  String _feedback = 'Tap the correct answer quickly';

  async.Timer? _timer;
  async.Timer? _nextQuestionTimer;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _generateQuestion();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _nextQuestionTimer?.cancel();
    _bgController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = async.Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isGameOver = true;
          _feedback = 'Time is up';
        });
        _completeSession();
        return;
      }
      setState(() {
        _remainingSeconds--;
      });
    });
  }

  void _generateQuestion() {
    final mode = _random.nextInt(3);

    if (mode == 0) {
      _operator = '+';
      _left = _random.nextInt(90) + 10;
      _right = _random.nextInt(90) + 10;
      _correctAnswer = _left + _right;
    } else if (mode == 1) {
      _operator = '-';
      _left = _random.nextInt(90) + 20;
      _right = _random.nextInt(_left - 9) + 10;
      _correctAnswer = _left - _right;
    } else {
      _operator = 'x';
      _left = _random.nextInt(12) + 2;
      _right = _random.nextInt(12) + 2;
      _correctAnswer = _left * _right;
    }

    _options = _buildOptions(_correctAnswer);
    _questionKey++;
    _acceptingInput = true;
  }

  List<int> _buildOptions(int answer) {
    final choices = <int>{answer};
    while (choices.length < 4) {
      final delta = _random.nextInt(41) - 20;
      if (delta == 0) continue;
      choices.add(max(0, answer + delta));
    }
    final list = choices.toList()..shuffle(_random);
    return list;
  }

  void _submitOption(int selected) {
    if (_isGameOver || !_acceptingInput) return;

    final isCorrect = selected == _correctAnswer;

    setState(() {
      _acceptingInput = false;
      _questionIndex++;
      if (isCorrect) {
        _score += 10;
        _correctCount++;
        _feedback = 'Correct +10';
      } else {
        _score = max(0, _score - 5);
        _remainingSeconds = max(0, _remainingSeconds - 5);
        _heartsLeft = max(0, _heartsLeft - 1);
        _timePenaltyTick++;
        _heartPenaltyTick++;
        _feedback = 'Wrong. Answer: $_correctAnswer';
      }

      if (_remainingSeconds == 0 ||
          _heartsLeft == 0 ||
          _questionIndex >= _maxQuestions) {
        _isGameOver = true;
        _feedback = _remainingSeconds == 0
            ? 'Time is up'
            : _heartsLeft == 0
            ? 'No hearts left'
            : 'Question limit reached';
      }
    });

    if (_isGameOver) {
      _completeSession();
      return;
    }

    _nextQuestionTimer?.cancel();
    _nextQuestionTimer = async.Timer(const Duration(milliseconds: 420), () {
      if (!mounted || _isGameOver) return;
      setState(() {
        _generateQuestion();
      });
    });
  }

  void _restart() {
    setState(() {
      _score = 0;
      _questionIndex = 0;
      _correctCount = 0;
      _remainingSeconds = 45;
      _heartsLeft = 5;
      _isGameOver = false;
      _sessionSubmitted = false;
      _feedback = 'Tap the correct answer quickly';
      _nextQuestionTimer?.cancel();
      _generateQuestion();
    });
    _startTimer();
  }

  void _completeSession() {
    if (_sessionSubmitted || !mounted) return;
    _sessionSubmitted = true;
    final elapsedSeconds = max(1, 45 - _remainingSeconds);
    final speedQpm = ((_questionIndex / elapsedSeconds) * 60).round();
    Navigator.of(context).pop(
      GameSessionResult(
        score: _score,
        totalQuestions: _questionIndex,
        correctAnswers: _correctCount,
        wrongAnswers: _questionIndex - _correctCount,
        speedQpm: speedQpm,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Math Speed'),
        actions: [
          TextButton(onPressed: _completeSession, child: const Text('End')),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _bgController,
              builder: (context, child) {
                return _MathAmbientBackdrop(progress: _bgController.value);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: GameVitalsHeader(
                    heartsLeft: _heartsLeft,
                    remainingSeconds: _remainingSeconds,
                    questionCount: _questionIndex,
                    maxQuestions: _maxQuestions,
                    heartPenaltyTick: _heartPenaltyTick,
                    timePenaltyTick: _timePenaltyTick,
                    showTimer: true,
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: Card(
                    elevation: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 460),
                            transitionBuilder: (child, animation) {
                              final slide =
                                  Tween<Offset>(
                                    begin: const Offset(1.2, -0.06),
                                    end: Offset.zero,
                                  ).animate(
                                    CurvedAnimation(
                                      parent: animation,
                                      curve: kElevateSlideCurve,
                                    ),
                                  );
                              final scale = Tween<double>(begin: 0.94, end: 1)
                                  .animate(
                                    CurvedAnimation(
                                      parent: animation,
                                      curve: kElevatePopCurve,
                                    ),
                                  );
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: slide,
                                  child: ScaleTransition(
                                    scale: scale,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              _isGameOver
                                  ? 'Final Score: $_score'
                                  : '$_left  $_operator  $_right  =  ?',
                              key: ValueKey('q$_questionKey'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (!_isGameOver)
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 360),
                              transitionBuilder: (child, animation) {
                                final slide =
                                    Tween<Offset>(
                                      begin: const Offset(1, 0),
                                      end: Offset.zero,
                                    ).animate(
                                      CurvedAnimation(
                                        parent: animation,
                                        curve: kElevateSlideCurve,
                                      ),
                                    );
                                return FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: slide,
                                    child: child,
                                  ),
                                );
                              },
                              child: Wrap(
                                key: ValueKey('opts$_questionKey'),
                                spacing: 10,
                                runSpacing: 10,
                                alignment: WrapAlignment.center,
                                children: List.generate(_options.length, (i) {
                                  return _AnimatedMathOption(
                                    key: ValueKey('opt$_questionKey-$i'),
                                    value: _options[i],
                                    delayMs: i * 85,
                                    enabled: _acceptingInput,
                                    onTap: () => _submitOption(_options[i]),
                                  );
                                }),
                              ),
                            ),
                          const SizedBox(height: 14),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Text(
                              _feedback,
                              key: ValueKey(_feedback),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _feedback.startsWith('Correct')
                                    ? Colors.green
                                    : Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_isGameOver)
                  FilledButton(
                    onPressed: _completeSession,
                    child: const Text('Back To Home'),
                  ),
                const SizedBox(height: 8),
                if (_isGameOver)
                  OutlinedButton(
                    onPressed: _restart,
                    child: const Text('Play Again'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MathAmbientBackdrop extends StatelessWidget {
  const _MathAmbientBackdrop({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final waveA = sin(progress * 2 * pi);
    final waveB = cos(progress * 2 * pi);

    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF8FBFF), Color(0xFFF1F6FF)],
              ),
            ),
          ),
        ),
        Positioned(
          top: 90 + (waveA * 16),
          right: -30 + (waveB * 18),
          child: _Blob(
            size: 180,
            color: const Color(0xFF1F6FEB).withValues(alpha: 0.10),
          ),
        ),
        Positioned(
          bottom: 70 + (waveB * 18),
          left: -45 + (waveA * 14),
          child: _Blob(
            size: 210,
            color: const Color(0xFF0EA5E9).withValues(alpha: 0.08),
          ),
        ),
      ],
    );
  }
}

class _AnimatedMathOption extends StatefulWidget {
  const _AnimatedMathOption({
    super.key,
    required this.value,
    required this.delayMs,
    required this.enabled,
    required this.onTap,
  });

  final int value;
  final int delayMs;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_AnimatedMathOption> createState() => _AnimatedMathOptionState();
}

class _AnimatedMathOptionState extends State<_AnimatedMathOption> {
  bool _visible = false;
  async.Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _delayTimer = async.Timer(Duration(milliseconds: widget.delayMs), () {
      if (!mounted) return;
      setState(() {
        _visible = true;
      });
    });
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      duration: const Duration(milliseconds: 280),
      curve: kElevateSlideCurve,
      offset: _visible ? Offset.zero : const Offset(-0.35, 0),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 260),
        opacity: _visible ? 1 : 0,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 260),
          curve: kElevatePopCurve,
          scale: _visible ? 1 : 0.88,
          child: SizedBox(
            width: 120,
            child: FilledButton.tonal(
              onPressed: widget.enabled ? widget.onTap : null,
              child: Text(
                '${widget.value}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MemoryGridGamePage extends StatefulWidget {
  const MemoryGridGamePage({super.key});

  @override
  State<MemoryGridGamePage> createState() => _MemoryGridGamePageState();
}

class _MemoryGridGamePageState extends State<MemoryGridGamePage> {
  final Random _random = Random();

  List<int> _targets = [];
  final Set<int> _selected = <int>{};
  bool _showTargets = true;

  int _round = 1;
  int _score = 0;
  String _feedback = 'Memorize the highlighted cells';

  @override
  void initState() {
    super.initState();
    _startRound();
  }

  Future<void> _startRound() async {
    _selected.clear();
    final count = min(3 + _round, 8);
    final pool = List<int>.generate(9, (i) => i)..shuffle(_random);

    setState(() {
      _targets = pool.take(count).toList();
      _showTargets = true;
      _feedback = 'Memorize pattern: Round $_round';
    });

    await Future<void>.delayed(const Duration(milliseconds: 1300));
    if (!mounted) return;

    setState(() {
      _showTargets = false;
      _feedback = 'Tap the cells in any order';
    });
  }

  void _tapCell(int index) {
    if (_showTargets) return;
    if (_selected.contains(index)) return;

    setState(() {
      _selected.add(index);
    });

    if (!_targets.contains(index)) {
      setState(() {
        _feedback = 'Wrong cell. Session ended.';
      });
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        Navigator.of(
          context,
        ).pop(GameSessionResult(score: _score, totalQuestions: _round));
      });
      return;
    }

    if (_selected.length == _targets.length) {
      setState(() {
        _score += _targets.length * 10;
        _round++;
        _feedback = 'Great memory. Next round!';
      });

      Future<void>.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        _startRound();
      });
    }
  }

  Color _cellColor(int index) {
    if (_showTargets && _targets.contains(index)) {
      return const Color(0xFF1F6FEB);
    }

    if (_selected.contains(index)) {
      return _targets.contains(index) ? const Color(0xFF059669) : Colors.red;
    }

    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Memory Grid'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(
              context,
            ).pop(GameSessionResult(score: _score, totalQuestions: _round)),
            child: const Text('End'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _StatChip(label: 'Round', value: '$_round'),
                    _StatChip(label: 'Score', value: '$_score'),
                    _StatChip(label: 'Targets', value: '${_targets.length}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _feedback,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 18),
            Expanded(
              child: GridView.builder(
                itemCount: 9,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () => _tapCell(index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: _cellColor(index),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.black12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 7,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ReactionGamePage extends StatefulWidget {
  const ReactionGamePage({super.key});

  @override
  State<ReactionGamePage> createState() => _ReactionGamePageState();
}

class _ReactionGamePageState extends State<ReactionGamePage> {
  late final ReactionFlameGame _game;
  int _round = 1;
  int _score = 0;
  String _status = 'Wait for green';
  bool _isReady = false;
  bool _isComplete = false;

  @override
  void initState() {
    super.initState();
    _game = ReactionFlameGame(
      onSnapshot: (snapshot) {
        if (!mounted) return;
        setState(() {
          _round = snapshot.round;
          _score = snapshot.score;
          _status = snapshot.status;
          _isReady = snapshot.isReady;
          _isComplete = snapshot.isComplete;
        });
      },
      onSessionFinished: (score) {
        if (!mounted) return;
        Navigator.of(
          context,
        ).pop(GameSessionResult(score: score, totalQuestions: 5));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reaction Tap'),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(GameSessionResult(score: _score)),
            child: const Text('End'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _StatChip(label: 'Round', value: '${min(_round, 5)}/5'),
                    _StatChip(label: 'Score', value: '$_score'),
                    _StatChip(
                      label: 'State',
                      value: _isReady ? 'Ready' : 'Wait',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: GameWidget(game: _game),
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Text(
                _isComplete ? 'Session Complete' : _status,
                key: ValueKey(_status),
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            if (_isComplete)
              FilledButton(
                onPressed: () => Navigator.of(
                  context,
                ).pop(GameSessionResult(score: _score, totalQuestions: 5)),
                child: const Text('Back To Home'),
              )
            else
              OutlinedButton(
                onPressed: () {
                  _game.restart();
                  setState(() {
                    _round = 1;
                    _score = 0;
                    _status = 'Wait for green';
                    _isReady = false;
                    _isComplete = false;
                  });
                },
                child: const Text('Restart'),
              ),
          ],
        ),
      ),
    );
  }
}

class ReactionSnapshot {
  const ReactionSnapshot({
    required this.round,
    required this.score,
    required this.status,
    required this.isReady,
    required this.isComplete,
  });

  final int round;
  final int score;
  final String status;
  final bool isReady;
  final bool isComplete;
}

class ReactionFlameGame extends FlameGame with TapCallbacks {
  ReactionFlameGame({
    required this.onSnapshot,
    required this.onSessionFinished,
  });

  final void Function(ReactionSnapshot snapshot) onSnapshot;
  final void Function(int score) onSessionFinished;
  final Random _random = Random();

  late final RectangleComponent _panel;
  async.Timer? _waitTimer;
  async.Timer? _nextTimer;
  async.Timer? _finishTimer;

  int _round = 1;
  int _score = 0;
  bool _isReady = false;
  bool _isComplete = false;
  DateTime? _startTime;

  @override
  Future<void> onLoad() async {
    _panel = RectangleComponent(
      anchor: Anchor.center,
      paint: Paint()..color = const Color(0xFFF97316),
    );
    add(_panel);
    _scheduleRound();
    _pushSnapshot('Wait for green');
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _panel.position = size / 2;
    _panel.size = size;
  }

  @override
  Color backgroundColor() => const Color(0xFF111827);

  @override
  void onTapDown(TapDownEvent event) {
    if (_isComplete) return;

    if (!_isReady) {
      _score = max(0, _score - 20);
      _setPanelColor(const Color(0xFFEF4444));
      _animatePulse();
      _pushSnapshot('Too early: -20');
      _scheduleRound();
      return;
    }

    final elapsed = DateTime.now().difference(_startTime!).inMilliseconds;
    final gained = max(10, 250 - elapsed);
    _score += gained;
    _round++;
    _isReady = false;
    _setPanelColor(const Color(0xFF1D4ED8));
    _animatePulse();
    _pushSnapshot('Reaction ${elapsed}ms: +$gained');

    if (_round > 5) {
      _isComplete = true;
      _pushSnapshot('Session Complete');
      _finishTimer?.cancel();
      _finishTimer = async.Timer(const Duration(milliseconds: 600), () {
        onSessionFinished(_score);
      });
      return;
    }

    _nextTimer?.cancel();
    _nextTimer = async.Timer(const Duration(milliseconds: 650), _scheduleRound);
  }

  void restart() {
    _cancelTimers();
    _round = 1;
    _score = 0;
    _isReady = false;
    _isComplete = false;
    _setPanelColor(const Color(0xFFF97316));
    _scheduleRound();
    _pushSnapshot('Wait for green');
  }

  void _scheduleRound() {
    if (_isComplete) return;
    _waitTimer?.cancel();
    _isReady = false;
    _setPanelColor(const Color(0xFFF97316));
    _pushSnapshot('Wait for green');

    final delay = 1200 + _random.nextInt(1800);
    _waitTimer = async.Timer(Duration(milliseconds: delay), () {
      _isReady = true;
      _startTime = DateTime.now();
      _setPanelColor(const Color(0xFF22C55E));
      _animatePulse();
      _pushSnapshot('TAP NOW');
    });
  }

  void _pushSnapshot(String status) {
    onSnapshot(
      ReactionSnapshot(
        round: _round,
        score: _score,
        status: status,
        isReady: _isReady,
        isComplete: _isComplete,
      ),
    );
  }

  void _setPanelColor(Color color) {
    _panel.paint = Paint()..color = color;
  }

  void _animatePulse() {
    _panel.add(
      ScaleEffect.to(
        Vector2.all(1.03),
        EffectController(duration: 0.10, reverseDuration: 0.12),
      ),
    );
  }

  void _cancelTimers() {
    _waitTimer?.cancel();
    _nextTimer?.cancel();
    _finishTimer?.cancel();
  }

  @override
  void onRemove() {
    _cancelTimers();
    super.onRemove();
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class GameVitalsHeader extends StatelessWidget {
  const GameVitalsHeader({
    super.key,
    required this.heartsLeft,
    required this.remainingSeconds,
    required this.questionCount,
    required this.maxQuestions,
    required this.heartPenaltyTick,
    required this.timePenaltyTick,
    this.showTimer = true,
  });

  final int heartsLeft;
  final int remainingSeconds;
  final int questionCount;
  final int maxQuestions;
  final int heartPenaltyTick;
  final int timePenaltyTick;
  final bool showTimer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runSpacing: 8,
        spacing: 8,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, animation) {
              final scale = Tween<double>(
                begin: 1.22,
                end: 1.0,
              ).animate(
                CurvedAnimation(parent: animation, curve: kElevatePopCurve),
              );
              return ScaleTransition(scale: scale, child: child);
            },
            child: _StatChip(
              key: ValueKey('hearts-$heartPenaltyTick'),
              label: 'Hearts',
              value:
                  '${'❤' * heartsLeft}${'♡' * (max(0, maxQuestions - heartsLeft))}',
            ),
          ),
          if (showTimer)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              transitionBuilder: (child, animation) {
                final scale = Tween<double>(
                  begin: 1.18,
                  end: 1.0,
                ).animate(
                  CurvedAnimation(parent: animation, curve: kElevatePopCurve),
                );
                return ScaleTransition(scale: scale, child: child);
              },
              child: _StatChip(
                key: ValueKey('time-penalty-$timePenaltyTick'),
                label: 'Time',
                value: '$remainingSeconds s',
              ),
            ),
          _StatChip(
            label: 'Questions',
            value: '${min(questionCount, maxQuestions)}/$maxQuestions',
          ),
        ],
      ),
    );
  }
}
