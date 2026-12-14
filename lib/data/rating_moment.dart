/// Decides when a player has played enough to be asked for a rating.
class RatingMoment {
  int sessions = 0;
  int days = 0;
  DateTime? lastAt;
  DateTime? askedAt;
  String? askedVersion;

  static const minSession = Duration(minutes: 3);
  static const _sessions = 4;
  static const _days = 3;
  static const _between = Duration(days: 120);

  /// Notes a play session that just ended. True when this is a good moment to
  /// ask; it then counts as asked.
  bool ended(
    Duration played, {
    required DateTime now,
    required String version,
  }) {
    if (played < minSession) return false;
    final last = lastAt;
    if (last == null || !_sameDay(last, now)) days++;
    sessions++;
    lastAt = now;
    if (sessions < _sessions || days < _days) return false;
    final asked = askedAt;
    if (asked != null &&
        (askedVersion == version || now.difference(asked) < _between)) {
      return false;
    }
    askedAt = now;
    askedVersion = version;
    return true;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Map<String, dynamic> toJson() => {
    'sessions': sessions,
    'days': days,
    'lastAt': lastAt?.toIso8601String(),
    'askedAt': askedAt?.toIso8601String(),
    'askedVersion': askedVersion,
  };

  static RatingMoment fromJson(Map<String, dynamic> j) {
    DateTime? at(String key) => DateTime.tryParse('${j[key]}');
    return RatingMoment()
      ..sessions = j['sessions'] ?? 0
      ..days = j['days'] ?? 0
      ..lastAt = at('lastAt')
      ..askedAt = at('askedAt')
      ..askedVersion = j['askedVersion'];
  }
}
