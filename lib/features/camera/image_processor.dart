import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

import '../../core/utils/post_rules.dart';

/// Output of [processPhoto]: square WebP files with no EXIF (SPEC 7.2), plus a
/// small JPEG used only on the device for the NSFW check.
class ProcessedPhoto {
  const ProcessedPhoto({
    required this.full,
    required this.thumb,
    required this.checkJpeg,
  });

  final Uint8List full; // 1080x1080 WebP, <= 200 KB when possible
  final Uint8List thumb; // 360x360 WebP
  final Uint8List checkJpeg; // 360x360 JPEG for the NSFW model
}

class _Squares {
  const _Squares(this.big, this.small);
  final Uint8List big; // 1080 JPEG q95, no EXIF
  final Uint8List small; // 360 JPEG q95, no EXIF
}

/// Center-crops to a square and resizes (runs in a background isolate).
_Squares _cropAndResize(Uint8List jpeg) {
  final decoded = img.decodeJpg(jpeg);
  if (decoded == null) throw const FormatException('decode failed');
  final oriented = img.bakeOrientation(decoded);
  final side = math.min(oriented.width, oriented.height);
  final square = img.copyCrop(
    oriented,
    x: (oriented.width - side) ~/ 2,
    y: (oriented.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final big = img.copyResize(
    square,
    width: PostRules.fullSize,
    height: PostRules.fullSize,
    interpolation: img.Interpolation.average,
  );
  final small = img.copyResize(
    big,
    width: PostRules.thumbSize,
    height: PostRules.thumbSize,
    interpolation: img.Interpolation.average,
  );
  // Drop all metadata before encoding.
  big.exif = img.ExifData();
  small.exif = img.ExifData();
  return _Squares(
    Uint8List.fromList(img.encodeJpg(big, quality: 95)),
    Uint8List.fromList(img.encodeJpg(small, quality: 95)),
  );
}

/// Turns the camera file into the files we upload.
Future<ProcessedPhoto> processPhoto(String cameraFilePath) async {
  // 1. Native decode + rotate by EXIF + shrink (fast, avoids decoding 12 MP
  //    in Dart). EXIF is not kept.
  final shrunk = await FlutterImageCompress.compressWithFile(
    cameraFilePath,
    minWidth: 1440,
    minHeight: 1440,
    quality: 95,
    autoCorrectionAngle: true,
    keepExif: false,
  );
  if (shrunk == null) throw const FormatException('compress failed');

  // 2. Crop square + exact sizes, off the UI thread.
  final squares = await compute(_cropAndResize, shrunk);

  // 3. WebP encode; lower quality until <= 200 KB.
  Uint8List? full;
  for (final q in PostRules.qualitySteps()) {
    full = await _webp(squares.big, PostRules.fullSize, q);
    if (full.lengthInBytes <= PostRules.fullMaxBytes) break;
  }
  final thumb = await _webp(
    squares.small,
    PostRules.thumbSize,
    PostRules.thumbQuality,
  );

  return ProcessedPhoto(full: full!, thumb: thumb, checkJpeg: squares.small);
}

Future<Uint8List> _webp(Uint8List jpeg, int size, int quality) =>
    FlutterImageCompress.compressWithList(
      jpeg,
      minWidth: size,
      minHeight: size,
      quality: quality,
      autoCorrectionAngle: false,
      format: CompressFormat.webp,
      keepExif: false,
    );
