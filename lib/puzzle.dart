import 'dart:math';
import 'puzzle_bank.dart';

const levels = ['Easy', 'Medium', 'Hard', 'Expert', 'Master', 'Extreme'];
final cells = List.generate(81, (i) => i);
int row(int i) => i ~/ 9;
int col(int i) => i % 9;
int box(int i) => 3 * (i ~/ 27) + col(i) ~/ 3;
final peers = [
  for (final i in cells)
    cells
        .where(
          (j) =>
              i != j &&
              (row(i) == row(j) || col(i) == col(j) || box(i) == box(j)),
        )
        .toList(),
];

// Track occupied digits for each row, column and box. Stop at two solutions.
int countSolutions(List<int> board) {
  final used = List.filled(27, 0);
  void flip(int i, int b) {
    used[row(i)] ^= b;
    used[9 + col(i)] ^= b;
    used[18 + box(i)] ^= b;
  }

  int mask(int i) =>
      1022 & ~(used[row(i)] | used[9 + col(i)] | used[18 + box(i)]);
  for (final i in cells) {
    if (board[i] == 0) continue;
    final b = 1 << board[i];
    if (mask(i) & b == 0) return 0;
    flip(i, b);
  }
  int search() {
    int best = -1, bits = 0, min = 10;
    for (final i in cells) {
      if (board[i] != 0) continue;
      final m = mask(i);
      if (m == 0) return 0;
      int n = 0;
      for (int x = m; x != 0; x &= x - 1) {
        n++;
      }
      if (n < min) {
        best = i;
        bits = m;
        min = n;
        if (n == 1) break;
      }
    }
    if (best < 0) return 1;
    int total = 0;
    for (int x = bits; x != 0 && total < 2; x &= x - 1) {
      final b = x & -x;
      board[best] = b.bitLength - 1;
      flip(best, b);
      total += search();
      flip(best, b);
      board[best] = 0;
    }
    return total > 1 ? 2 : total;
  }

  return search();
}

class Game {
  final int level;
  final List<int> clues, solution;
  List<int> values, notes;
  int mistakes = 0;
  bool hintUsed = false;
  int elapsedMs = 0;
  final history = <(List<int>, List<int>)>[];
  Game(this.level, this.clues, this.solution)
      : values = [...clues],
        notes = List.filled(81, 0);

  factory Game.generate(int level, [int? seed]) {
    final random = Random(seed);
    List<int> triple() => [0, 1, 2]..shuffle(random);
    List<int> order() => [
          for (final b in triple())
            for (final k in triple()) 3 * b + k,
        ];
    final rows = order(),
        cols = order(),
        digits = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(random);
    // Permute whole bands/stacks, their rows/columns, and the digits.
    // All preserve both the unique solution and the required techniques.
    final transpose = random.nextBool();
    final entries = puzzleBank[level];
    final entry = entries[random.nextInt(entries.length)];
    List<int> unpack(int offset) => [
          for (final i in cells)
            decode(
                entry,
                offset +
                    9 * rows[transpose ? col(i) : row(i)] +
                    cols[transpose ? row(i) : col(i)],
                digits)
        ];
    return Game(level, unpack(0), unpack(81));
  }
  static int decode(String entry, int index, List<int> digits) {
    final value = entry.codeUnitAt(index) - 48;
    return value == 0 ? 0 : digits[value - 1];
  }

  factory Game.fromJson(Map<String, dynamic> data) {
    List<int> read(String key) => List<int>.from(data[key]);
    return Game(data['level'], read('clues'), read('solution'))
      ..values = read('values')
      ..notes = read('notes')
      ..mistakes = data['mistakes']
      ..hintUsed = data['hintUsed'] ?? false
      ..elapsedMs = data['elapsedMs'] ?? 0;
  }
  Map<String, dynamic> toJson() => {
        'level': level,
        'clues': clues,
        'solution': solution,
        'values': values,
        'notes': notes,
        'mistakes': mistakes,
        'hintUsed': hintUsed,
        'elapsedMs': elapsedMs,
      };
  int get total => clues.where((v) => v == 0).length;
  int get solved =>
      cells.where((i) => clues[i] == 0 && values[i] == solution[i]).length;
  bool get done => solved == total;
  bool digitComplete(int digit, {required bool check}) {
    if (digit == 0) return false;
    return cells
            .where(
                (i) => values[i] == digit && (!check || solution[i] == digit))
            .length >=
        9;
  }

  // Only signal newly completed groups that contain the last placement.
  Set<Completion> completions(int i, {required bool check}) {
    final n = values[i];
    if (n == 0 || (check && n != solution[i])) return {};
    bool full(int Function(int) group) => cells.every((j) =>
        group(j) != group(i) ||
        (check ? values[j] == solution[j] : values[j] != 0));
    return {
      if (digitComplete(n, check: check)) Completion.digit,
      if (full(row)) Completion.row,
      if (full(col)) Completion.column,
      if (full(box)) Completion.box,
      if (done) Completion.puzzle,
    };
  }

  int? useHint(int selected) {
    if (hintUsed || done) return null;
    final i = values[selected] != solution[selected]
        ? selected
        : cells.firstWhere((j) => values[j] == 0,
            orElse: () => cells.firstWhere((j) => values[j] != solution[j]));
    hintUsed = true;
    enter(i, solution[i]);
    return i;
  }

  void enter(int i, int n, {bool pencil = false, bool check = true}) {
    if (clues[i] != 0 || done) return;
    if (pencil && values[i] != 0) return;
    if (!pencil && values[i] == n && notes[i] == 0) return;
    history.add(([...values], [...notes]));
    if (pencil) {
      notes[i] ^= 1 << n;
      return;
    }
    notes[i] = 0;
    values[i] = n;
    if (n == 0) return;
    if (check && n != solution[i]) {
      mistakes++;
      return;
    }
    for (final j in peers[i]) {
      notes[j] &= ~(1 << n);
    }
  }

  void undo() {
    if (history.isEmpty) return;
    final previous = history.removeLast();
    values = previous.$1;
    notes = previous.$2;
  }
}

enum Completion { digit, row, column, box, puzzle }

String formatTime(int milliseconds) {
  final time = Duration(milliseconds: milliseconds);
  String two(int n) => n.toString().padLeft(2, '0');
  final hours = time.inHours == 0 ? '' : '${two(time.inHours)}:';
  return '$hours${two(time.inMinutes % 60)}:${two(time.inSeconds % 60)}';
}

// Persist the accumulated play time, never a wall-clock timestamp.
class PlayClock {
  final Stopwatch _watch = Stopwatch();
  int _base = 0;
  int get elapsedMs => _base + _watch.elapsedMilliseconds;
  void load(int savedMs) {
    _base = savedMs;
    _watch
      ..stop()
      ..reset();
  }

  void setActive(bool active) {
    if (active) {
      _watch.start();
    } else {
      _watch.stop();
    }
  }
}
