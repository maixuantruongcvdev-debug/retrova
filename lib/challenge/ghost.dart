import 'dart:convert';

/// How the score of one run went: each change and the frame it came in. Small
/// enough to travel inside a challenge link, so a friend's run can be shown
/// next to one's own without any server.
class RunTrace {
  RunTrace([List<(int, int)>? steps]) : _steps = steps ?? [];

  final List<(int frame, int score)> _steps;

  static const _mostSteps = 400;

  List<(int frame, int score)> get steps => List.unmodifiable(_steps);
  bool get isEmpty => _steps.isEmpty;
  int get last => _steps.isEmpty ? 0 : _steps.last.$2;

  void add(int frame, int score) {
    if (score == last || _steps.length >= _mostSteps) return;
    _steps.add((frame, score));
  }

  void clear() => _steps.clear();

  RunTrace copy() => RunTrace([..._steps]);

  /// The score this run had at [frame].
  int at(int frame) {
    var score = 0;
    for (final (f, s) in _steps) {
      if (f > frame) break;
      score = s;
    }
    return score;
  }

  String encode() {
    final out = <int>[];
    void number(int v) {
      while (v > 127) {
        out.add(v & 127 | 128);
        v >>= 7;
      }
      out.add(v);
    }

    var frame = 0, score = 0;
    for (final (f, s) in _steps) {
      final change = s - score;
      number(f - frame);
      number(change >= 0 ? change * 2 : -change * 2 - 1);
      frame = f;
      score = s;
    }
    return base64Url.encode(out).replaceAll('=', '');
  }

  /// Null when [text] is not a run that ends at [score] within [frames]: it
  /// comes out of a link, so anything can be in it.
  static RunTrace? decode(
    String? text, {
    required int score,
    required int frames,
  }) {
    if (text == null || text.isEmpty || text.length > 4000) return null;
    final List<int> data;
    try {
      data = base64Url.decode(base64Url.normalize(text));
    } on FormatException {
      return null;
    }
    var at = 0;
    int? number() {
      var v = 0, shift = 0;
      while (at < data.length && shift < 28) {
        final b = data[at++];
        v |= (b & 127) << shift;
        if (b < 128) return v;
        shift += 7;
      }
      return null;
    }

    final steps = <(int, int)>[];
    var frame = 0, points = 0;
    while (at < data.length) {
      final f = number(), c = number();
      if (f == null || c == null || steps.length >= _mostSteps) return null;
      frame += f;
      points += c.isEven ? c ~/ 2 : -(c + 1) ~/ 2;
      if (frame > frames || points < 0 || points > 0xFFFF) return null;
      steps.add((frame, points));
    }
    return points == score ? RunTrace(steps) : null;
  }
}

/// The best run of one challenge on this device.
class BestRun {
  const BestRun({required this.score, required this.seed, this.trace});

  final int score;
  final int seed;
  final RunTrace? trace;

  Map<String, dynamic> toJson() => {
    'score': score,
    'seed': seed,
    if (trace != null) 'trace': trace!.encode(),
  };

  static BestRun fromJson(Map<String, dynamic> j) {
    final score = j['score'] as int;
    return BestRun(
      score: score,
      seed: j['seed'] as int? ?? 0,
      trace: RunTrace.decode(
        j['trace'] as String?,
        score: score,
        frames: 1 << 20,
      ),
    );
  }
}
