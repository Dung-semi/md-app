import 'dart:typed_data';

import 'package:nsfw_detector_flutter/nsfw_detector_flutter.dart';

/// On-device NSFW filter (SPEC 7.6). Returns true when the photo must be
/// blocked. If the model cannot run, the photo is allowed (reports are the
/// second line of defence) — the failure is not shown to the user.
class NsfwChecker {
  static NsfwDetector? _detector;
  static double? _threshold;

  static Future<bool> isBlocked(Uint8List jpeg, double threshold) async {
    try {
      if (_detector == null || _threshold != threshold) {
        _detector = await NsfwDetector.load(threshold: threshold);
        _threshold = threshold;
      }
      final result = await _detector!.detectNSFWFromBytes(jpeg);
      return result != null && result.score >= threshold;
    } catch (_) {
      return false;
    }
  }
}
