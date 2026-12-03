/// Business rules for taking and posting a photo (SPEC 6.3, 7.1).
class PostRules {
  const PostRules._();

  static const maxPhotoAge = Duration(minutes: 15);
  static const captionMax = 200;
  static const placeLabelMax = 80;
  static const fullSize = 1080;
  static const thumbSize = 360;
  static const fullMaxBytes = 200 * 1024;
  static const fullStartQuality = 75;
  static const fullMinQuality = 35;
  static const thumbQuality = 70;

  /// Photo must be posted within 15 minutes of pressing the shutter.
  static bool isFresh(DateTime takenAt, {DateTime? now}) {
    final n = now ?? DateTime.now();
    return n.difference(takenAt) <= maxPhotoAge;
  }

  /// WebP qualities to try, from best to worst, until the file is small enough.
  static List<int> qualitySteps() => [
        for (var q = fullStartQuality; q >= fullMinQuality; q -= 10) q,
      ];
}

/// Whether the shutter may be pressed for the current GPS fix.
enum GpsGate { noPermission, serviceOff, waiting, mocked, inaccurate, ok }

GpsGate evaluateGps({
  required bool hasPermission,
  required bool serviceEnabled,
  required double? accuracyM,
  required bool isMocked,
  required double maxAccuracyM,
}) {
  if (!hasPermission) return GpsGate.noPermission;
  if (!serviceEnabled) return GpsGate.serviceOff;
  if (accuracyM == null) return GpsGate.waiting;
  if (isMocked) return GpsGate.mocked;
  if (accuracyM > maxAccuracyM) return GpsGate.inaccurate;
  return GpsGate.ok;
}
