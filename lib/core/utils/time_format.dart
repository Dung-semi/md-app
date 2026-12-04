/// Vietnamese time formatting, always in Asia/Ho_Chi_Minh (UTC+7, no DST).
class TimeFormat {
  const TimeFormat._();

  static const _vnOffset = Duration(hours: 7);

  /// Wall-clock time in Vietnam for [t] (returned as a UTC DateTime whose
  /// fields read as Vietnam local time).
  static DateTime toVietnam(DateTime t) => t.toUtc().add(_vnOffset);

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// "vừa xong", "5 phút trước", "2 giờ trước", "hôm qua", "3 ngày trước",
  /// then "03/12" (same year) or "03/12/2025".
  static String relative(DateTime t, {DateTime? now}) {
    final n = (now ?? DateTime.now()).toUtc();
    final diff = n.difference(t.toUtc());
    if (diff.inSeconds < 60) return 'vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';

    final vt = toVietnam(t);
    final vn = toVietnam(n);
    final dayT = DateTime.utc(vt.year, vt.month, vt.day);
    final dayN = DateTime.utc(vn.year, vn.month, vn.day);
    final days = dayN.difference(dayT).inDays;
    if (days <= 1) return 'hôm qua';
    if (days < 7) return '$days ngày trước';
    if (vt.year == vn.year) return '${_two(vt.day)}/${_two(vt.month)}';
    return '${_two(vt.day)}/${_two(vt.month)}/${vt.year}';
  }

  /// "14:32 03/12/2026"
  static String full(DateTime t) {
    final v = toVietnam(t);
    return '${_two(v.hour)}:${_two(v.minute)} '
        '${_two(v.day)}/${_two(v.month)}/${v.year}';
  }

  /// "2 giờ trước · 14:32 03/12/2026"
  static String relativeAndFull(DateTime t, {DateTime? now}) =>
      '${relative(t, now: now)} · ${full(t)}';

  /// "14:32" (Vietnam time).
  static String clock(DateTime t) {
    final v = toVietnam(t);
    return '${_two(v.hour)}:${_two(v.minute)}';
  }

  static int _vnDayDiff(DateTime t, DateTime now) {
    final vt = toVietnam(t);
    final vn = toVietnam(now);
    return DateTime.utc(
      vn.year,
      vn.month,
      vn.day,
    ).difference(DateTime.utc(vt.year, vt.month, vt.day)).inDays;
  }

  static bool sameDay(DateTime a, DateTime b) => _vnDayDiff(a, b) == 0;

  /// Conversation list: "14:32" today, "Hôm qua", "03/12", "03/12/2025".
  static String chatListTime(DateTime t, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final days = _vnDayDiff(t, n);
    if (days <= 0) return clock(t);
    if (days == 1) return 'Hôm qua';
    final vt = toVietnam(t);
    if (vt.year == toVietnam(n).year) {
      return '${_two(vt.day)}/${_two(vt.month)}';
    }
    return '${_two(vt.day)}/${_two(vt.month)}/${vt.year}';
  }

  /// Day separator in a chat: "Hôm nay", "Hôm qua", "03/12/2026".
  static String dayLabel(DateTime t, {DateTime? now}) {
    final days = _vnDayDiff(t, now ?? DateTime.now());
    if (days <= 0) return 'Hôm nay';
    if (days == 1) return 'Hôm qua';
    final vt = toVietnam(t);
    return '${_two(vt.day)}/${_two(vt.month)}/${vt.year}';
  }

  /// "Tháng 12/2026"
  static String monthLabel(DateTime t) {
    final v = toVietnam(t);
    return 'Tháng ${v.month}/${v.year}';
  }

  /// Sort/group key for a month, e.g. 202612.
  static int monthKey(DateTime t) {
    final v = toVietnam(t);
    return v.year * 100 + v.month;
  }
}
