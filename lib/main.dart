import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'puzzle.dart';
import 'device.dart' as device;
import 'board_effects.dart';
import 'wordmark.dart';

const blue = Color(0xff345eaa), ink = Color(0xff29445b);
const muted = Color(0xff747c8b);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SharedPreferences.getInstance();
  runApp(SudokuApp(store));
}

class SudokuApp extends StatefulWidget {
  final SharedPreferences store;
  const SudokuApp(this.store, {super.key});
  @override
  State<SudokuApp> createState() => _SudokuAppState();
}

class _SudokuAppState extends State<SudokuApp> {
  late bool dark;

  @override
  void initState() {
    super.initState();
    final saved = widget.store.getString('themeMode');
    if (saved == 'light' || saved == 'dark') {
      dark = saved == 'dark';
    } else {
      // First launch or migration from the previous System setting.
      dark = device.systemDark() ??
          (WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark);
      widget.store.setString('themeMode', dark ? 'dark' : 'light');
    }
    device.syncBars(dark);
  }

  void changeTheme(bool next) {
    setState(() => dark = next);
    widget.store.setString('themeMode', next ? 'dark' : 'light');
    device.syncBars(next);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Sudoku',
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        themeAnimationDuration: const Duration(milliseconds: 200),
        theme: ThemeData(
            colorSchemeSeed: blue,
            scaffoldBackgroundColor: Colors.white,
            splashFactory: NoSplash.splashFactory),
        darkTheme: ThemeData(
            brightness: Brightness.dark,
            colorSchemeSeed: const Color(0xff87baff),
            scaffoldBackgroundColor: const Color(0xff101722),
            splashFactory: NoSplash.splashFactory),
        home: Sudoku(widget.store, onTheme: changeTheme),
      );
}

class Sudoku extends StatefulWidget {
  final SharedPreferences store;
  final ValueChanged<bool> onTheme;
  const Sudoku(this.store, {super.key, required this.onTheme});
  @override
  State<Sudoku> createState() => _SudokuState();
}

class _SudokuState extends State<Sudoku>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  bool get dark => Theme.of(context).brightness == Brightness.dark;
  Color get accent => dark ? const Color(0xff88bbff) : blue;
  Color get secondary => dark ? const Color(0xffa8b6cb) : muted;
  Color get heading => dark ? const Color(0xffe6f0ff) : ink;
  bool haptics = true;
  void feedback(String kind) {
    if (haptics) device.pulse(kind);
  }

  Game? current;
  Game get game => current!;
  bool playing = false,
      showScore = true,
      showMistakes = true,
      finished = false,
      pencil = false,
      highlight = true,
      errors = true;
  int selected = 0, locked = 0;
  final clock = PlayClock();
  late final AnimationController animation;
  BoardWave? wave;
  bool get active =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  void syncClock() {
    clock.setActive(playing && !game.done && active);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    animation = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && playing && game.done) {
          setState(() => finished = true);
        }
      });
    haptics = widget.store.getBool('haptics') ?? true;
    showScore = widget.store.getBool('showScore') ?? true;
    showMistakes = widget.store.getBool('showMistakes') ?? true;
    final saved = widget.store.getString('game');
    if (saved != null) current = Game.fromJson(jsonDecode(saved));
    highlight = widget.store.getBool('highlight') ?? true;
    errors = widget.store.getBool('errors') ?? true;
  }

  @override
  void dispose() {
    animation.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!playing || game.done) return;
    clock.setActive(state == AppLifecycleState.resumed);
    if (state != AppLifecycleState.resumed) save();
  }

  void save() {
    game.elapsedMs = clock.elapsedMs;
    if (game.done) {
      widget.store.remove('game');
    } else {
      widget.store.setString('game', jsonEncode(game));
    }
  }

  void start(Game next) {
    setState(() {
      current = next;
      playing = true;
      animation.stop();
      wave = null;
      finished = pencil = false;
      clock.load(next.elapsedMs);
      syncClock();
      selected = game.values.indexOf(0);
      if (selected < 0) selected = 0;
      locked = 0;
    });
    save();
  }

  void home() {
    animation.stop();
    clock.setActive(false);
    save();
    setState(() {
      playing = false;
      if (game.done) current = null;
    });
  }

  Future<bool> confirm(String title, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: const Text('Your current progress will be cleared.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> newGame({bool daily = false}) async {
    final date = DateTime.now();
    final level = daily
        ? 1
        : await showModalBottomSheet<int>(
            context: context,
            backgroundColor: Colors.transparent,
            useSafeArea: true,
            builder: (ctx) => SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Material(
                color: Theme.of(ctx).colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < levels.length; i++) ...[
                        if (i > 0)
                          const Divider(height: 1, indent: 18, endIndent: 18),
                        InkWell(
                          onTap: () => Navigator.pop(ctx, i),
                          child: SizedBox(
                            height: 58,
                            child: Center(
                              child: Text(
                                levels[i],
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 21,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
    if (level == null || !mounted) return;
    if (current != null &&
        !game.done &&
        !await confirm('Start a new game?', 'Start')) return;
    if (mounted)
      start(
        Game.generate(
          level,
          daily ? date.year * 10000 + date.month * 100 + date.day : null,
        ),
      );
  }

  void settings() {
    bool night = widget.store.getString('themeMode') == 'dark';
    showModalBottomSheet<void>(
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          Widget toggle(
            String title,
            String key,
            bool value,
            ValueChanged<bool> change,
          ) =>
              SwitchListTile(
                title: Text(title),
                value: value,
                onChanged: (v) {
                  setState(() => change(v));
                  refresh(() {});
                  widget.store.setBool(key, v);
                },
              );
          return SafeArea(
            child: SingleChildScrollView(
                child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: const Text('Appearance', semanticsLabel: 'Dark mode'),
                  value: night,
                  inactiveTrackColor: const Color(0xffdae4f1),
                  inactiveThumbColor: Colors.white,
                  activeTrackColor: const Color(0xff8ec4ff),
                  activeThumbColor: const Color(0xff103563),
                  trackOutlineColor:
                      const WidgetStatePropertyAll(Colors.transparent),
                  thumbIcon: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected)
                          ? const Icon(Icons.dark_mode_rounded,
                              size: 18, color: Color(0xffdcedff))
                          : const Icon(Icons.light_mode_rounded,
                              size: 18, color: Color(0xffed990a))),
                  onChanged: (value) {
                    refresh(() => night = value);
                    widget.onTheme(value);
                  },
                ),
                toggle('Haptic feedback', 'haptics', haptics, (v) {
                  haptics = v;
                  if (v) feedback('lock');
                }),
                toggle(
                  'Highlight row, column and box',
                  'highlight',
                  highlight,
                  (v) => highlight = v,
                ),
                toggle(
                    'Show score', 'showScore', showScore, (v) => showScore = v),
                toggle('Show mistake count', 'showMistakes', showMistakes,
                    (v) => showMistakes = v),
                toggle('Check mistakes', 'errors', errors, (v) {
                  errors = v;
                  releaseCompletedDigit();
                }),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Hold a number to lock it. Tap it again to unlock.',
                    style: TextStyle(color: secondary),
                  ),
                ),
              ],
            )),
          );
        },
      ),
    );
  }

  void releaseCompletedDigit() {
    if (!pencil && game.digitComplete(locked, check: errors)) locked = 0;
  }

  void place(int i, int digit, {bool useHint = false}) {
    if (game.done) return;
    final before = game.history.length;
    setState(() {
      selected = i;
      if (useHint) {
        final revealed = game.useHint(i);
        if (revealed == null) return;
        selected = revealed;
        pencil = false;
        locked = 0;
      } else {
        game.enter(i, digit, pencil: pencil && digit != 0, check: errors);
      }
      if (game.history.length == before) return;
      releaseCompletedDigit();
      if (game.done) clock.setActive(false);
      if (wave?.delays.containsKey(selected) ?? false) {
        animation.stop();
        wave = null;
      }
      if (!pencil && game.values[selected] != 0) {
        final groups = game.completions(selected, check: errors);
        if (groups.isNotEmpty) {
          feedback(game.done ? 'solved' : 'complete');
          wave = BoardWave(game, selected, groups);
          animation.duration = Duration(milliseconds: wave!.durationMs.round());
          animation.forward(from: 0);
        }
      } else if (digit == 0) {
        animation.stop();
        wave = null;
      }
    });
    if (game.history.length != before) save();
  }

  void undo() {
    if (game.done || game.history.isEmpty) return;
    setState(() {
      animation.stop();
      wave = null;
      game.undo();
      releaseCompletedDigit();
    });
    save();
  }

  Widget button(String label, VoidCallback action, {bool light = false}) =>
      SizedBox(
        width: 330,
        height: 54,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: light
                ? (dark ? const Color(0xff223b58) : const Color(0xffe3efff))
                : const Color(0xff266fd2),
            foregroundColor: light ? accent : Colors.white,
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          onPressed: action,
          child: Text(label),
        ),
      );

  Widget menu(BuildContext context) {
    final date =
        MaterialLocalizations.of(context).formatMediumDate(DateTime.now());
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xff162941), Color(0xff101722), Color(0xff142134)]
              : const [Color(0xffeef6ff), Colors.white, Color(0xffeff6fd)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: () => newGame(daily: true),
                    child: Container(
                      width: 190,
                      height: 218,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: dark
                              ? const [Color(0xff3466a1), Color(0xff173c73)]
                              : const [Color(0xff72c2fa), Color(0xff047feb)],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x2704488a),
                            blurRadius: 22,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            color: Colors.white,
                            size: 40,
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'DAILY CHALLENGE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            date,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const DecoratedBox(
                            decoration: ShapeDecoration(
                              color: Colors.white24,
                              shape: StadiumBorder(),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 25,
                                vertical: 6,
                              ),
                              child: Text(
                                'Play',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: MediaQuery.sizeOf(context).height * .10),
                const SudokuWordmark(),
                SizedBox(height: MediaQuery.sizeOf(context).height * .12),
                if (current != null) ...[
                  button(
                    'Continue  ·  ${levels[game.level]}',
                    () => start(game),
                  ),
                  const SizedBox(height: 12),
                ],
                button('New Game', () => newGame(), light: current != null),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget tile(int i, double side) {
    final v = game.values[i], fixed = game.clues[i] != 0;
    final match = locked != 0 ? locked : game.values[selected];
    final color = i == selected && locked == 0
        ? (dark ? const Color(0xff26527b) : const Color(0xffb2dffd))
        : v != 0 && v == match
            ? (dark ? const Color(0xff254361) : const Color(0xffc4d8eb))
            : highlight && locked == 0 && peers[selected].contains(i)
                ? (dark ? const Color(0xff192a3e) : const Color(0xffe5edf4))
                : Theme.of(context).scaffoldBackgroundColor;
    BorderSide edge(int k) => k % 3 == 0
        ? BorderSide(
            color: dark ? const Color(0xffa0afc2) : const Color(0xff444650),
            width: 2)
        : BorderSide(
            color: dark ? const Color(0xff394c64) : const Color(0xffbfc6cf),
            width: 1);
    return GestureDetector(
      key: ValueKey('cell-$i'),
      onTap: () {
        if (locked == 0) {
          setState(() => selected = i);
        } else {
          place(i, locked);
        }
      },
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          border: Border(
            top: edge(row(i)),
            left: edge(col(i)),
            right: col(i) == 8 ? edge(9) : BorderSide.none,
            bottom: row(i) == 8 ? edge(9) : BorderSide.none,
          ),
        ),
        child: v != 0
            ? Text(
                '$v',
                style: TextStyle(
                  fontSize: side * .68,
                  height: 1,
                  color: fixed
                      ? (dark ? const Color(0xfff2f6ff) : Colors.black)
                      : errors && v != game.solution[i]
                          ? (dark ? const Color(0xffff9393) : Colors.red)
                          : accent,
                ),
              )
            : game.notes[i] == 0
                ? null
                : Column(
                    children: [
                      for (int r = 0; r < 3; r++)
                        Expanded(
                          child: Row(
                            children: [
                              for (int n = r * 3 + 1; n <= r * 3 + 3; n++)
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      game.notes[i] & (1 << n) != 0 ? '$n' : '',
                                      style: TextStyle(
                                        fontSize: side * .24,
                                        height: 1,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }

  Widget tool(String label, Widget icon, VoidCallback? action,
      {String? badge, bool active = false}) {
    final color = action == null
        ? (dark ? const Color(0xff677990) : const Color(0xffbac1cd))
        : active
            ? accent
            : secondary;
    return Expanded(
        child: Semantics(
            button: true,
            enabled: action != null,
            child: InkWell(
                onTap: action,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                      width: 72,
                      height: 38,
                      child: Stack(alignment: Alignment.center, children: [
                        IconTheme(
                            data: IconThemeData(color: color, size: 30),
                            child: icon),
                        if (badge != null)
                          Positioned(
                              top: 0,
                              right: 0,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 120),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 2),
                                constraints: const BoxConstraints(
                                    minWidth: 20, minHeight: 18),
                                decoration: BoxDecoration(
                                    color: active
                                        ? blue
                                        : (dark
                                            ? const Color(0xff546780)
                                            : const Color(0xffabb4c1)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: Theme.of(context)
                                            .scaffoldBackgroundColor,
                                        width: 1.4)),
                                child: Text(badge,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        letterSpacing: .4,
                                        height: 1.1)),
                              ))
                      ])),
                  const SizedBox(height: 4),
                  Text(label,
                      style:
                          TextStyle(color: color, fontWeight: FontWeight.w600)),
                ]))));
  }

  Widget stat(String label, String value, CrossAxisAlignment alignment) =>
      Column(
        crossAxisAlignment: alignment,
        children: [
          Text(label, style: TextStyle(color: secondary)),
          DefaultTextStyle(
            style: TextStyle(
                color: secondary, fontSize: 16, fontWeight: FontWeight.w600),
            child: label == 'Score'
                ? TweenAnimationBuilder<int>(
                    tween: IntTween(end: int.parse(value)),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    builder: (context, points, _) => Text('$points'),
                  )
                : Text(value),
          ),
        ],
      );
  Widget keypad(double size) => Row(children: [
        for (int n = 1; n <= 9; n++)
          Expanded(
              child: SizedBox(
                  height: size * .15 + 6,
                  child: !pencil && game.digitComplete(n, check: errors)
                      ? Center(
                          child: Icon(Icons.check_rounded,
                              color: secondary,
                              size: size * .075,
                              semanticLabel: '$n complete'))
                      : DigitKey(
                          key: ValueKey('key-$n'),
                          digit: n,
                          size: size,
                          locked: locked,
                          toggleLock: () {
                            setState(() => locked = locked == n ? 0 : n);
                            if (locked != 0) feedback('lock');
                          },
                          enter: () => place(selected, n),
                        )))
      ]);

  Widget play() => SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final size = max(
              288.0,
              min(540.0, min(bounds.maxWidth - 12, bounds.maxHeight - 260)),
            );
            final space =
                max(12.0, min(44.0, (bounds.maxHeight - size - 220) / 4));
            return Center(
              child: SingleChildScrollView(
                child: SizedBox(
                  width: size,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Home',
                            onPressed: home,
                            icon: Icon(Icons.arrow_back_ios_new, color: accent),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Restart',
                            icon: Icon(Icons.refresh, color: accent, size: 30),
                            onPressed: () async {
                              if (await confirm('Restart puzzle?', 'Restart') &&
                                  mounted)
                                start(
                                    Game(game.level, game.clues, game.solution)
                                      ..hintUsed = game.hintUsed);
                            },
                          ),
                          IconButton(
                            tooltip: 'Settings',
                            onPressed: settings,
                            icon: Icon(
                              Icons.settings_outlined,
                              color: accent,
                              size: 28,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: max(6.0, space - 20)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            stat(
                              'Difficulty',
                              levels[game.level],
                              CrossAxisAlignment.start,
                            ),
                            if (showScore)
                              stat(
                                'Score',
                                '${(errors ? game.solved : game.total - game.values.where((v) => v == 0).length) * 10}',
                                CrossAxisAlignment.center,
                              ),
                            if (errors && showMistakes)
                              stat(
                                'Mistakes',
                                '${game.mistakes}',
                                CrossAxisAlignment.end,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox.square(
                        dimension: size,
                        child: CustomPaint(
                            foregroundPainter: wave == null
                                ? null
                                : WavePainter(animation, wave!, game.values,
                                    DefaultTextStyle.of(context).style),
                            child: RepaintBoundary(
                                child: Column(
                              children: [
                                for (int r = 0; r < 9; r++)
                                  Expanded(
                                    child: Row(
                                      children: [
                                        for (int c = 0; c < 9; c++)
                                          Expanded(
                                              child: tile(9 * r + c, size / 9)),
                                      ],
                                    ),
                                  ),
                              ],
                            ))),
                      ),
                      SizedBox(height: space),
                      Row(children: [
                        tool('Undo', const Icon(Icons.undo_rounded),
                            game.history.isEmpty ? null : undo),
                        tool(
                            'Erase',
                            CustomPaint(
                                size: const Size.square(30),
                                painter: ToolPainter(
                                    eraser: true, color: secondary)),
                            () => place(selected, 0)),
                        tool(
                            'Notes',
                            CustomPaint(
                                size: const Size.square(30),
                                painter: ToolPainter(
                                    eraser: false,
                                    color: pencil ? accent : secondary)),
                            () => setState(() {
                                  pencil = !pencil;
                                  releaseCompletedDigit();
                                }),
                            badge: pencil ? 'ON' : 'OFF',
                            active: pencil),
                        tool(
                            'Hint',
                            const Icon(Icons.lightbulb_outline),
                            game.hintUsed
                                ? null
                                : () => place(selected, 0, useHint: true),
                            badge: game.hintUsed ? null : '1',
                            active: !game.hintUsed),
                      ]),
                      SizedBox(height: space),
                      keypad(size),
                      SizedBox(height: 14 + min(20.0, space - 6)),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !playing,
        onPopInvokedWithResult: (popped, result) {
          if (!popped && playing) home();
        },
        child: Scaffold(
          body: TweenAnimationBuilder<double>(
            key: ValueKey(!playing
                ? 'menu'
                : finished
                    ? 'solved'
                    : 'playing'),
            tween: Tween(begin: 0.0, end: 1.0),
            duration: Duration(
                milliseconds: MediaQuery.disableAnimationsOf(context)
                    ? 0
                    : (finished ? 320 : 220)),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                    offset: Offset(0, (finished ? 18 : 9) * (1 - value)),
                    child: child)),
            child: !playing
                ? menu(context)
                : finished
                    ? Center(
                        child: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                            Icon(Icons.check_circle_outline,
                                color: accent, size: 62),
                            const SizedBox(height: 16),
                            Text('Puzzle solved!',
                                style: TextStyle(
                                    color: heading,
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            Text('Solved in ${formatTime(game.elapsedMs)}',
                                style:
                                    TextStyle(color: secondary, fontSize: 20)),
                            const SizedBox(height: 36),
                            button('New Game', () => newGame()),
                            TextButton(
                                onPressed: home, child: const Text('Home')),
                          ])))
                    : IgnorePointer(ignoring: game.done, child: play()),
          ),
        ),
      );
}

// Give feedback on contact, before Flutter resolves tap versus long press.
class DigitKey extends StatefulWidget {
  final int digit, locked;
  final double size;
  final VoidCallback enter, toggleLock;
  const DigitKey(
      {super.key,
      required this.digit,
      required this.locked,
      required this.size,
      required this.enter,
      required this.toggleLock});
  @override
  State<DigitKey> createState() => _DigitKeyState();
}

class _DigitKeyState extends State<DigitKey> {
  bool pressed = false;
  void preview(bool value) {
    if (pressed != value) setState(() => pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final blue = dark ? const Color(0xff88bbff) : const Color(0xff345eaa);
    final n = widget.digit;
    final active = widget.locked == n;
    final style =
        TextStyle(fontSize: widget.size * .102, height: 1.2, color: blue);
    final unit = widget.size / 9;
    return Listener(
      onPointerDown: (_) => preview(true),
      onPointerUp: (_) => preview(false),
      onPointerCancel: (_) => preview(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.locked == 0 ? widget.enter : widget.toggleLock,
        onLongPress: () {
          preview(false);
          widget.toggleLock();
        },
        onTapCancel: () => preview(false),
        child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.circle,
                    size: 6, color: active ? blue : Colors.transparent),
                Text('$n',
                    style: style.copyWith(
                        color: widget.locked != 0 && !active
                            ? (dark
                                ? const Color(0xff44546b)
                                : const Color(0xffd6deeb))
                            : blue)),
              ]),
              if (pressed)
                Positioned(
                    bottom: 0,
                    width: unit * .9,
                    height: unit * 2.65,
                    child: IgnorePointer(
                        child: ExcludeSemantics(
                            child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: dark ? const Color(0xff213856) : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [
                            BoxShadow(color: Color(0x22000000), blurRadius: 9)
                          ]),
                      child: Column(children: [
                        const SizedBox(height: 6),
                        Container(
                            width: unit * .46,
                            height: 3,
                            color: const Color(0xffadb8c7)),
                        Expanded(
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('$n', style: style))),
                        const Spacer(),
                        Icon(Icons.circle_outlined,
                            size: unit * .45, color: const Color(0xffc4d8eb)),
                        SizedBox(height: unit * .33)
                      ]),
                    )))),
            ]),
      ),
    );
  }
}
