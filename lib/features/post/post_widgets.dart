import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../data/post_repository.dart';

/// "Ẩn danh" / author name, as shown under a photo (SPEC 7.4).
String authorLabel(PostDetail p) {
  if (p.isAnonymous) return p.isMine ? S.anonymousMine : S.anonymous;
  return p.authorShownName ?? S.anonymous;
}

/// Full image with the thumbnail as placeholder.
class PostImage extends StatelessWidget {
  const PostImage({super.key, required this.fullUrl, required this.thumbUrl});
  final String fullUrl;
  final String thumbUrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CachedNetworkImage(
      imageUrl: fullUrl,
      fit: BoxFit.cover,
      placeholder: (_, _) => CachedNetworkImage(
        imageUrl: thumbUrl,
        fit: BoxFit.cover,
        placeholder: (_, _) =>
            ColoredBox(color: scheme.surfaceContainerHighest),
      ),
      errorWidget: (_, _, _) => ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: const Icon(Icons.broken_image_outlined),
      ),
    );
  }
}
