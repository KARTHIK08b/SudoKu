import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/puzzle.dart';
import 'package:sudoku/puzzle_bank.dart';
import '../tool/rate.dart';

import 'dart:convert';

void main() {
  for (int level = 0; level < levels.length; level++) {
    test('Unique puzzles for ${levels[level]}', () {
      for (int seed = 1; seed <= 30; seed++) {
        final g = Game.generate(level, seed);
        expect(rate(g.clues), level);
        expect(countSolutions(g.clues), 1);
        expect(countSolutions(g.solution), 1);
        for (final i in cells) {
          g.enter(i, g.solution[i]);
        }
        expect(g.done, isTrue);
      }
    });
  }
  test('Every base puzzle has the published grade and one matching solution',
      () {
    for (int level = 0; level < levels.length; level++) {
      for (final pair in puzzleBank[level]) {
        final digits = pair.split('').map(int.parse).toList();
        final clues = digits.sublist(0, 81), answer = digits.sublist(81);
        expect(countSolutions(clues), 1);
        expect(countSolutions(answer), 1);
        expect(
            cells.every((i) =>
                answer[i] != 0 && (clues[i] == 0 || clues[i] == answer[i])),
            isTrue);
        expect(rate(clues), level);
      }
    }
  });
  test('Notes, cleanup, undo and resume', () {
    final g = Game.generate(1, 42);
    final i = g.clues.indexOf(0),
        j = peers[i].firstWhere((k) => g.clues[k] == 0);
    final n = g.solution[i];
    g.enter(j, n, pencil: true);
    g.enter(i, n);
    expect(g.notes[j], 0);
    g.undo();
    expect(g.notes[j], 1 << n);
    final copy = Game.fromJson(jsonDecode(jsonEncode(g)));
    expect(copy.notes, g.notes);
    expect(copy.values, g.values);
  });
  test('Hint is spent even after undo and resume. Older games still load.', () {
    final g = Game.generate(1, 71)..elapsedMs = 10000;
    final i = g.clues.indexOf(0);
    expect(g.useHint(i), i);
    expect(g.values[i], g.solution[i]);
    g.undo();
    final copy = Game.fromJson(jsonDecode(jsonEncode(g)));
    expect(copy.elapsedMs, 10000);
    expect(copy.useHint(i), isNull);
    final old = Game.fromJson(g.toJson()
      ..remove('elapsedMs')
      ..remove('hintUsed'));
    expect(old.elapsedMs, 0);
    expect(old.hintUsed, isFalse);
  });

  test(
      'Unchecked moves count as entries without penalizing or revealing errors',
      () {
    final g = Game.generate(1, 31);
    final i = g.clues.indexOf(0);
    final n = g.solution[i] % 9 + 1;
    g.enter(i, n, check: false);
    expect(g.mistakes, 0);
    expect(g.values[i], n);
    g.undo();
    g.enter(i, n);
    expect(g.mistakes, 1);
    expect(g.completions(i, check: true), isEmpty);
  });

  test('A wrong digit cannot solve a full board', () {
    final g = Game.generate(1, 1);
    final i = g.clues.indexOf(0);
    g.values = [...g.solution]..[i] = 0;
    g.enter(i, g.solution[i] % 9 + 1, check: false);
    expect(g.done, isFalse);
    expect(g.completions(i, check: false), isNot(contains(Completion.puzzle)));
    g.enter(i, g.solution[i]);
    expect(g.completions(i, check: true), Completion.values.toSet());
    expect(g.done, isTrue);
  });

  test('Only active time accumulates across backgrounding and reload',
      () async {
    final clock = PlayClock()
      ..load(65000)
      ..setActive(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    clock.setActive(false);
    final saved = clock.elapsedMs;
    expect(saved, greaterThan(65000));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(clock.elapsedMs, saved);
    clock.load(saved);
    clock.setActive(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(clock.elapsedMs, greaterThan(saved));
    expect(formatTime(65000), '01:05');
    expect(formatTime(3661000), '01:01:01');
  });
}
