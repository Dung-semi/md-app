import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/utils/post_rules.dart';
import '../../core/widget/home_widget_service.dart';
import '../../data/auth_repository.dart';
import '../../data/place_label.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';
import 'image_processor.dart';
import 'nsfw_checker.dart';

/// "Trước khi đăng" (SPEC 6.3). Pops `true` when posted, `false` to retake.
class ComposeScreen extends ConsumerStatefulWidget {
  const ComposeScreen({
    super.key,
    required this.filePath,
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.takenAt,
  });

  final String filePath;
  final double lat;
  final double lng;
  final double accuracyM;
  final DateTime takenAt;

  @override
  ConsumerState<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends ConsumerState<ComposeScreen> {
  final _caption = TextEditingController();
  final _place = TextEditingController();
  bool _placeEdited = false;
  bool _settingPlace = false;
  bool _placeLoading = true;
  bool _anonymous = false;
  bool _posting = false;
  ProcessedPhoto? _photo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _place.addListener(() {
      if (!_settingPlace) _placeEdited = true;
    });
    _prepare();
    _loadPlace();
  }

  @override
  void dispose() {
    _caption.dispose();
    _place.dispose();
    super.dispose();
  }

  /// Image processing + NSFW check (runs alongside [_loadPlace]).
  Future<void> _prepare() async {
    try {
      final photo = await processPhoto(widget.filePath);
      File(widget.filePath).delete().ignore(); // original keeps EXIF
      final cfg = await ref.read(appConfigProvider.future);
      final blocked = await NsfwChecker.isBlocked(
        photo.checkJpeg,
        cfg.nsfwThreshold,
      );
      if (!mounted) return;
      if (blocked) {
        await _blockAndRetake(S.nsfwBlocked);
        return;
      }
      setState(() => _photo = photo);
    } catch (_) {
      if (mounted) setState(() => _error = S.imageProcessFailed);
    }
  }

  /// One Nominatim /reverse call per photo (allowed: "lúc đăng ảnh").
  Future<void> _loadPlace() async {
    String label;
    try {
      final geo = await ref.read(geocoderProvider.future);
      label = await geo.reverse(widget.lat, widget.lng);
    } catch (_) {
      label = buildPlaceLabel(null, widget.lat, widget.lng);
    }
    if (!mounted) return;
    setState(() {
      if (!_placeEdited) {
        _settingPlace = true;
        _place.text = label;
        _settingPlace = false;
      }
      _placeLoading = false;
    });
  }

  Future<void> _blockAndRetake(String message) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(S.retake),
          ),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _post() async {
    final photo = _photo;
    if (photo == null || _posting) return;
    final place = _place.text.trim();
    if (place.isEmpty) {
      _snack(S.placeLabelEmpty);
      return;
    }
    if (!PostRules.isFresh(widget.takenAt)) {
      await _blockAndRetake(S.photoTooOld);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _posting = true);
    try {
      await ref
          .read(postRepositoryProvider)
          .create(
            NewPost(
              full: photo.full,
              thumb: photo.thumb,
              caption: _caption.text.trim(),
              placeLabel: truncateLabel(place, PostRules.placeLabelMax),
              isAnonymous: _anonymous,
              lat: widget.lat,
              lng: widget.lng,
              accuracyM: widget.accuracyM,
              takenAt: widget.takenAt,
            ),
          );
      ref.invalidate(myPostsProvider);
      HomeWidgetService.refresh(ref.read(supabaseClientProvider));
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _posting = false);
      if (e.message == S.photoTooOld) {
        await _blockAndRetake(S.photoTooOld);
      } else {
        _snack(e.message);
      }
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _confirmDiscard() async {
    if (_posting) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.discardTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(S.discard),
          ),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(S.beforePost),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _confirmDiscard,
          ),
        ),
        body: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text(S.retake),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _photo == null
                          ? ColoredBox(
                              color: scheme.surfaceContainerHighest,
                              child: const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(),
                                    SizedBox(height: 12),
                                    Text(S.processing),
                                  ],
                                ),
                              ),
                            )
                          : Image.memory(_photo!.full, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _caption,
                    maxLength: PostRules.captionMax,
                    maxLines: 3,
                    minLines: 1,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: S.captionHint),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _place,
                    maxLength: PostRules.placeLabelMax,
                    decoration: InputDecoration(
                      labelText: S.placeLabel,
                      prefixIcon: const Icon(Icons.place_outlined),
                      suffixIcon: _placeLoading
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : const Icon(Icons.edit_outlined),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(S.postAnonymous),
                    subtitle: const Text(S.postAnonymousHint),
                    value: _anonymous,
                    onChanged: _posting
                        ? null
                        : (v) => setState(() => _anonymous = v),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _photo == null || _posting ? null : _post,
                      child: _posting
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text(S.posting),
                              ],
                            )
                          : const Text(
                              S.post,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
