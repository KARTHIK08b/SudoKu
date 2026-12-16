import 'dart:io';
import 'dart:math';
import '../lib/puzzle.dart';
import 'rate.dart';

final rng = Random(72663);

// Randomized minimum-remaining-values search for a complete board.
List<int> solution() {
  final board = List.filled(81, 0);
  final used = List.filled(27, 0);
  final order = [...cells]..shuffle(rng);
  bool fill() {
    int best = -1, mask = 0, fewest = 10;
    for (final i in order) {
      if (board[i] != 0) continue;
      final m = 1022 & ~(used[row(i)] | used[9 + col(i)] | used[18 + box(i)]);
      if (m == 0) return false;
      int n = 0;
      for (int bits = m; bits != 0; bits &= bits - 1) {
        n++;
      }
      if (n < fewest) {
        best = i;
        mask = m;
        fewest = n;
      }
    }
    if (best < 0) return true;
    final groups = [row(best), 9 + col(best), 18 + box(best)];
    final choices = [
      for (int n = 1; n <= 9; n++)
        if (mask & (1 << n) != 0) n
    ]..shuffle(rng);
    for (final n in choices) {
      board[best] = n;
      for (final g in groups) {
        used[g] |= 1 << n;
      }
      if (fill()) return true;
      for (final g in groups) {
        used[g] ^= 1 << n;
      }
      board[best] = 0;
    }
    return false;
  }

  if (!fill()) throw StateError('Generation failed');
  return board;
}

void main() {
  const target = 96;
  final bank = [for (final _ in levels) <String>[]];
  int iteration = 0;
  while (bank.any((group) => group.length < target)) {
    final answer = solution(), clues = [...answer];
    final goal = bank[0].length < target
        ? 34 + rng.nextInt(6)
        : bank[1].length < target
            ? 45 + rng.nextInt(5)
            : 57;
    int blanks = 0;
    for (final i in [...cells]..shuffle(rng)) {
      clues[i] = 0;
      if (countSolutions(clues) != 1) {
        clues[i] = answer[i];
      } else if (++blanks == goal) {
        break;
      }
    }
    final grade = rate(clues);
    if (bank[grade].length < target && (grade != 0 || goal <= 39)) {
      bank[grade].add(clues.join() + answer.join());
    }
    if (++iteration % 1000 == 0)
      print('$iteration ${bank.map((b) => b.length)}');
  }
  final out = StringBuffer(
      '// Generated offline by tool/generate_bank.dart. Each entry is clues + solution.\nconst puzzleBank = [\n');
  for (int level = 0; level < bank.length; level++) {
    out.writeln('  [ // ${levels[level]}');
    for (final puzzle in bank[level]) {
      out.writeln("    '$puzzle',");
    }
    out.writeln('  ],');
  }
  out.writeln('];');
  File('lib/puzzle_bank.dart').writeAsStringSync(out.toString());
  print('Graded $iteration boards, kept ${target * bank.length}.');
}
