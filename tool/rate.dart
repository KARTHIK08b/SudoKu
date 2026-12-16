import '../lib/puzzle.dart';

final units = [
  for (final group in [row, col, box])
    for (int k = 0; k < 9; k++) cells.where((i) => group(i) == k).toList()
];

bool _single(int mask) => mask != 0 && (mask & (mask - 1)) == 0;

// Apply each technique in parallel rounds so the rating is independent of
// row, column and digit order. Only used when building and testing the bank.
int rate(List<int> clues) {
  final board = [...clues];
  final options = List.filled(81, 1022);
  var grade = 0, hiddenRounds = 0;
  while (true) {
    var empty = false;
    for (final i in cells) {
      if (board[i] != 0) {
        options[i] = 0;
        continue;
      }
      empty = true;
      for (final j in peers[i]) {
        options[i] &= ~(1 << board[j]);
      }
      if (options[i] == 0) throw StateError('Invalid puzzle');
    }
    if (!empty) return grade;
    var changed = false;
    for (final i in cells) {
      if (_single(options[i])) {
        board[i] = options[i].bitLength - 1;
        changed = true;
      }
    }
    if (changed) continue;
    // Hidden singles. Hard needs more than one round of this technique.
    for (final unit in units) {
      int seen = 0, repeated = 0;
      for (final i in unit) {
        repeated |= seen & options[i];
        seen |= options[i];
      }
      for (final i in unit) {
        final unique = options[i] & ~repeated;
        if (unique != 0) {
          board[i] = unique.bitLength - 1;
          changed = true;
        }
      }
    }
    if (changed) {
      hiddenRounds++;
      if (grade < 3) grade = hiddenRounds == 1 ? 1 : 2;
      continue;
    }
    // Locked candidates, including both pointing and claiming.
    final remove = List.filled(81, 0);
    for (final unit in units) {
      for (int bit = 2; bit <= 512; bit <<= 1) {
        final spots = unit.where((i) => options[i] & bit != 0).toList();
        if (spots.isEmpty) continue;
        final first = spots.first;
        for (final target in [
          units[row(first)],
          units[9 + col(first)],
          units[18 + box(first)]
        ]) {
          if (target == unit || !spots.every(target.contains)) continue;
          for (final i in target) {
            if (!unit.contains(i)) remove[i] |= bit;
          }
        }
      }
    }
    bool eliminate() {
      var any = false;
      for (final i in cells) {
        if (options[i] & remove[i] != 0) {
          options[i] &= ~remove[i];
          any = true;
        }
      }
      return any;
    }

    if (eliminate()) {
      if (grade < 3) grade = 3;
      continue;
    }
    // Naked pairs.
    for (final unit in units) {
      for (final i in unit) {
        final pair = options[i];
        if (!_single(pair & (pair - 1))) continue;
        if (unit.where((j) => options[j] == pair).length != 2) continue;
        for (final j in unit) {
          if (options[j] != pair) remove[j] |= pair;
        }
      }
    }
    if (!eliminate()) return 5; // Requires techniques beyond this solver.
    grade = 4;
  }
}
