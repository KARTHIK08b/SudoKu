import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/main.dart';
import 'package:sudoku/puzzle.dart';
import 'package:sudoku/board_effects.dart';

Future<SharedPreferences> launch(WidgetTester tester,
    {Game? saved, Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(
      {if (saved != null) 'game': jsonEncode(saved)});
  final store = await SharedPreferences.getInstance();
  await tester.pumpWidget(SudokuApp(store));
  await tester.pumpAndSettle();
  return store;
}

Future<void> tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Game load(SharedPreferences store) =>
    Game.fromJson(jsonDecode(store.getString('game')!));
Finder key(int n) => find.byKey(ValueKey('key-$n'));
Finder cell(int i) => find.byKey(ValueKey('cell-$i'));

void main() {
  testWidgets('Home wordmark stays centred and labelled in both themes',
      (tester) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    for (final brightness in Brightness.values) {
      platform.platformBrightnessTestValue = brightness;
      await launch(tester, size: const Size(320, 640));
      final logo = find.bySemanticsLabel('SudoKu');
      expect(logo, findsOneWidget);
      expect(tester.getCenter(logo).dx, 160);
      expect(tester.getRect(logo).top,
          greaterThan(tester.getRect(find.text('Play')).bottom));
      expect(tester.getRect(logo).bottom,
          lessThan(tester.getRect(find.text('New Game')).top));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('System preference migrates once using device brightness',
      (tester) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.dark;
    SharedPreferences.setMockInitialValues({'themeMode': 'system'});
    final store = await SharedPreferences.getInstance();
    await tester.pumpWidget(SudokuApp(store));
    await tester.pumpAndSettle();
    expect(store.getString('themeMode'), 'dark');
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.text('New Game'))).brightness,
        Brightness.dark);
  });

  testWidgets(
      'Appearance switch has just two states and persists across restart',
      (tester) async {
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    final g = Game.generate(1, 42);
    final store = await launch(tester, saved: g, size: const Size(360, 700));
    await tap(tester, 'Continue  ·  Medium');
    Brightness appearance() => Theme.of(tester.element(cell(0))).brightness;
    expect(appearance(), Brightness.light);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('System'), findsNothing);
    expect(find.text('Dark'), findsNothing);
    expect(find.text('Light'), findsNothing);
    final control = find.widgetWithText(SwitchListTile, 'Appearance');
    final button = find.descendant(of: control, matching: find.byType(Switch));
    expect(tester.widget<Switch>(button).value, isFalse);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(button).value, isTrue);
    expect(appearance(), Brightness.dark);
    await tap(tester, 'Haptic feedback');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(store.getString('themeMode'), 'dark');
    expect(store.getBool('haptics'), isFalse);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(SudokuApp(store));
    await tester.pumpAndSettle();
    await tap(tester, 'Continue  ·  Medium');
    expect(appearance(), Brightness.dark);
    expect(load(store).values, g.values);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(button).value, isTrue);
    await tap(tester, 'Appearance');
    expect(tester.widget<Switch>(button).value, isFalse);
    expect(store.getString('themeMode'), 'light');
    expect(appearance(), Brightness.light);
  });

  testWidgets(
      'Lock and completions pulse once, disabling feedback silences them',
      (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate')
        calls.add(call.arguments.toString());
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final g = Game.generate(1, 42);
    final i = g.clues.indexOf(0), n = g.solution[i];
    final j = cells.firstWhere((k) => g.clues[k] == 0 && g.solution[k] != n);
    g.values = [...g.solution]
      ..[i] = 0
      ..[j] = 0;
    await launch(tester, saved: g);
    await tap(tester, 'Continue  ·  Medium');
    await tester.longPress(key(n));
    await tester.pumpAndSettle();
    await tester.tap(cell(i));
    await tester.pumpAndSettle();
    expect(calls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact'
    ]);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tap(tester, 'Haptic feedback');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.longPress(key(g.solution[j]));
    await tester.pumpAndSettle();
    await tester.tap(cell(j));
    await tester.pumpAndSettle();
    expect(find.text('Puzzle solved!'), findsOneWidget);
    expect(calls.length, 2);
  });

  testWidgets('Single hint, undo, app switch, home and resume', (tester) async {
    final store = await launch(tester);
    await tap(tester, 'New Game');
    await tap(tester, 'Medium');
    expect(find.text('0/43'), findsNothing);
    expect(find.byTooltip('Pause'), findsNothing);
    await tap(tester, 'Hint');
    expect(load(store).solved, 1);
    await tap(tester, 'Undo');
    await tap(tester, 'Hint');
    expect(load(store).solved, 0);
    expect(load(store).hintUsed, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    final ms = load(store).elapsedMs;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(load(store).elapsedMs, ms);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsNothing);
    expect(find.text('Hint'), findsOneWidget);
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    await tap(tester, 'Continue  ·  Medium');
    await tap(tester, 'Hint');
    expect(load(store).solved, 0);
  });

  testWidgets('Key preview, digit lock, Notes, undo, waves and solve time',
      (tester) async {
    final g = Game.generate(1, 42);
    final i = g.clues.indexOf(0), n = g.solution[i];
    final j = cells.firstWhere((k) => g.clues[k] == 0 && g.solution[k] != n);
    g.values = [...g.solution]
      ..[i] = 0
      ..[j] = 0;
    g.elapsedMs = 65000;
    final store = await launch(tester, saved: g, size: const Size(360, 780));
    await tap(tester, 'Continue  ·  Medium');
    expect(find.textContaining('Solved in'), findsNothing);
    final press = await tester.startGesture(tester.getCenter(key(n)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.descendant(of: key(n), matching: find.text('$n')),
        findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 550));
    await press.up();
    await tester.pumpAndSettle();
    await tester.tap(cell(i));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));
    expect(key(n), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(8));
    expect(load(store).values[i], n);
    await tap(tester, 'Notes');
    expect(key(n), findsOneWidget);
    await tester.longPress(key(n));
    await tester.pumpAndSettle();
    await tap(tester, 'Notes');
    expect(key(n), findsNothing);
    await tap(tester, 'Undo');
    expect(key(n), findsOneWidget);
    await tester.tap(cell(i));
    await tester.pumpAndSettle();
    expect(load(store).values[i], 0);
    await tester.tap(key(n));
    await tester.pumpAndSettle();
    await tester.tap(cell(j));
    await tester.pump();
    await tester.tap(key(g.solution[j]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Puzzle solved!'), findsNothing);
    expect(store.getString('game'), isNull);
    await tester.pumpAndSettle();
    expect(find.text('Puzzle solved!'), findsOneWidget);
    expect(
        find.textContaining(RegExp(r'^Solved in 01:0[5-9]$')), findsOneWidget);
  });

  testWidgets('Independent score, mistakes and checking preferences',
      (tester) async {
    final g = Game.generate(1, 42);
    final store = await launch(tester, saved: g, size: const Size(360, 690));
    await tap(tester, 'Continue  ·  Medium');
    Future<void> settings() async {
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
    }

    Future<void> close() async {
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }

    await settings();
    await tap(tester, 'Show score');
    await tap(tester, 'Show mistake count');
    await close();
    expect(find.text('Mistakes'), findsNothing);
    expect(find.text('Score'), findsNothing);
    final i = g.clues.indexOf(0), wrong = g.solution[i] % 9 + 1;
    await tester.tap(key(wrong));
    await tester.pumpAndSettle();
    expect(load(store).mistakes, 1);
    final digit = find.descendant(of: cell(i), matching: find.text('$wrong'));
    expect(tester.widget<Text>(digit).style!.color, Colors.red);
    await settings();
    await tap(tester, 'Check mistakes');
    await close();
    expect(tester.widget<Text>(digit).style!.color, blue);
    await tap(tester, 'Erase');
    await tester.tap(key(wrong));
    await tester.pumpAndSettle();
    expect(load(store).mistakes, 1);
    for (final pref in ['errors', 'showScore', 'showMistakes']) {
      expect(store.getBool(pref), isFalse);
    }
  });

  test('Matching digits pulse together, lines and boxes spread from the move',
      () {
    final g = Game.generate(1, 42);
    g.values = [...g.solution];
    for (final kind in Completion.values) {
      final wave = BoardWave(g, 40, {kind});
      expect(wave.delays.length, kind == Completion.puzzle ? 81 : 9);
      expect(wave.delays[40], 0);
      if (kind == Completion.digit) {
        expect(wave.delays.values.every((t) => t == 0), isTrue);
      } else {
        expect(wave.delays.values.where((t) => t > 0), isNotEmpty);
      }
    }
  });
}
