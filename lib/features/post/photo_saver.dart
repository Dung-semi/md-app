import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;

import '../../core/strings.dart';
import '../../data/auth_repository.dart';

/// Saves a post's full image into the phone's gallery (album "MD").
/// Converted to JPEG so every gallery/app can open it. Save-only: there is
/// still no way to post a photo from the gallery (CLAUDE.md rule 6).
class PhotoSaver {
  const PhotoSaver._();

  static Future<void> save(String url, String postId) async {
    if (!await Gal.hasPermission(toAlbum: true) &&
        !await Gal.requestPermission(toAlbum: true)) {
      throw const AppException(S.saveNoPermission);
    }
    final http.Response res;
    try {
      res = await http.get(Uri.parse(url));
    } catch (_) {
      throw const AppException(S.errNetwork);
    }
    if (res.statusCode != 200) throw const AppException(S.saveFailed);
    try {
      final jpg = await FlutterImageCompress.compressWithList(
        res.bodyBytes,
        format: CompressFormat.jpeg,
        quality: 95,
        minWidth: 1080,
        minHeight: 1080,
        keepExif: false,
      );
      await Gal.putImageBytes(
        jpg,
        album: 'MD',
        name: 'MD_${postId.substring(0, 8)}',
      );
    } on GalException {
      throw const AppException(S.saveFailed);
    } catch (e) {
      if (e is AppException) rethrow;
      throw const AppException(S.saveFailed);
    }
  }
}
