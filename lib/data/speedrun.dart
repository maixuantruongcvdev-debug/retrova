/// What a player wants to time in one game, and how fast it went so far.
/// Times are milliseconds of game time: frames played, so neither pauses nor
/// fast forward change them.
class SpeedrunPlan {
  SpeedrunPlan({
    List<String>? splits,
    this.best = const [],
    this.gold = const [],
    this.attempts = 0,
  }) : splits = splits ?? ['Finish'];

  List<String> splits;

  /// Time at each split of the best run. Empty while there is none.
  List<int> best;

  /// The shortest time each part ever took, 0 where there is none.
  List<int> gold;

  int attempts;

  int? get record => best.isEmpty ? null : best.last;

  /// The same splits in another order, or other ones, make old times useless.
  void setSplits(List<String> names) {
    splits = names;
    best = const [];
    gold = const [];
  }

  Map<String, dynamic> toJson() => {
    'splits': splits,
    'best': best,
    'gold': gold,
    'attempts': attempts,
  };

  static SpeedrunPlan fromJson(Map<String, dynamic> j) {
    final plan = SpeedrunPlan(
      splits: List<String>.from(j['splits'] ?? const ['Finish']),
      best: List<int>.from(j['best'] ?? const []),
      gold: List<int>.from(j['gold'] ?? const []),
      attempts: j['attempts'] ?? 0,
    );
    if (plan.splits.isEmpty) plan.splits = ['Finish'];
    if (plan.best.length != plan.splits.length) plan.best = const [];
    if (plan.gold.length != plan.splits.length) plan.gold = const [];
    return plan;
  }
}

/// A run with the clock on.
class SpeedrunRun {
  SpeedrunRun(this.plan, this.fps) : _before = plan.best;

  final SpeedrunPlan plan;
  final double fps;

  /// The best run until now: this one may take its place.
  final List<int> _before;

  int _frames = 0;
  final List<int> times = [];

  /// Why this run does not count, or null when it does.
  String? practice;

  int get elapsed => (_frames * 1000 / fps).round();

  bool get done => times.length >= plan.splits.length;

  String get current => done ? plan.splits.last : plan.splits[times.length];

  void tick(int frames) {
    if (!done) _frames += frames;
  }

  /// How far behind the best run the last split was. Negative is faster.
  int? get behind => times.isEmpty || _before.length < times.length
      ? null
      : times.last - _before[times.length - 1];

  /// Whether the part that just ended was the fastest ever.
  bool goldSplit = false;

  /// Whether this was the best run of all.
  bool record = false;

  /// Ends the current part. True when that was the end of a new best run.
  bool split() {
    if (done) return false;
    final i = times.length;
    final part = elapsed - (times.isEmpty ? 0 : times.last);
    times.add(elapsed);
    goldSplit = false;
    if (practice != null) return false;
    if (plan.gold.length != plan.splits.length) {
      plan.gold = List.filled(plan.splits.length, 0);
    }
    if (plan.gold[i] == 0 || part < plan.gold[i]) {
      goldSplit = plan.gold[i] != 0;
      plan.gold = [...plan.gold]..[i] = part;
    }
    if (!done) return false;
    final record = plan.record;
    if (record != null && elapsed >= record) return false;
    plan.best = [...times];
    return this.record = true;
  }
}

/// 1:02.35, or 1:00:02.3 for long runs.
String runTime(int ms) {
  final sign = ms < 0 ? '−' : '';
  ms = ms.abs();
  String two(int v) => v.toString().padLeft(2, '0');
  final h = ms ~/ 3600000, m = ms ~/ 60000 % 60, s = ms ~/ 1000 % 60;
  return h > 0
      ? '$sign$h:${two(m)}:${two(s)}.${ms ~/ 100 % 10}'
      : '$sign$m:${two(s)}.${two(ms ~/ 10 % 100)}';
}

/// +1.2 or −0:12.30 against another time.
String runDelta(int ms) {
  final a = ms.abs();
  // Too close to call with one digit.
  if (a < 50) return '±0.0';
  final sign = ms <= 0 ? '−' : '+';
  return a < 60000
      ? '$sign${(a / 1000).toStringAsFixed(1)}'
      : '$sign${runTime(a)}';
}
