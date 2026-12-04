import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/press_feedback.dart';
import '../../core/strings.dart';
import '../../core/utils/post_rules.dart';
import '../../data/local_store.dart';
import '../../data/providers.dart';
import 'compose_screen.dart';

/// Square in-app camera (SPEC 6.3). Pops with `true` after a successful post.
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with WidgetsBindingObserver {
  // Camera
  List<CameraDescription> _cameras = const [];
  int _camIndex = 0;
  CameraController? _ctrl;
  String? _cameraError;
  bool _flashOn = false;
  bool _busy = false;

  // Location (foreground only)
  StreamSubscription<Position>? _posSub;
  StreamSubscription<ServiceStatus>? _serviceSub;
  Position? _pos;
  bool _hasPermission = false;
  bool _deniedForever = false;
  bool _serviceOn = true;
  DateTime _lastSaved = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
    _initLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _posSub?.cancel();
    _serviceSub?.cancel();
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final c = _ctrl;
      _ctrl = null;
      if (mounted) setState(() {});
      c?.dispose();
      _posSub?.cancel();
      _posSub = null;
    } else if (state == AppLifecycleState.resumed) {
      if (_ctrl == null) _initCamera();
      _initLocation(request: false);
    }
  }

  // ---------------------------------------------------------------- camera
  Future<void> _initCamera() async {
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
        final back = _cameras.indexWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
        );
        _camIndex = back < 0 ? 0 : back;
      }
      if (_cameras.isEmpty) {
        setState(() => _cameraError = S.cameraError);
        return;
      }
      final ctrl = CameraController(
        _cameras[_camIndex],
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await ctrl.initialize();
      await ctrl
          .setFlashMode(_flashOn ? FlashMode.always : FlashMode.off)
          .catchError((_) {});
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      final old = _ctrl;
      setState(() {
        _ctrl = ctrl;
        _cameraError = null;
      });
      await old?.dispose();
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(
        () => _cameraError = e.code.startsWith('CameraAccessDenied')
            ? S.cameraNoPermission
            : S.cameraError,
      );
    } catch (_) {
      if (mounted) setState(() => _cameraError = S.cameraError);
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _busy) return;
    _camIndex = (_camIndex + 1) % _cameras.length;
    final old = _ctrl;
    setState(() => _ctrl = null);
    await old?.dispose();
    await _initCamera();
  }

  Future<void> _toggleFlash() async {
    final c = _ctrl;
    if (c == null) return;
    setState(() => _flashOn = !_flashOn);
    try {
      await c.setFlashMode(_flashOn ? FlashMode.always : FlashMode.off);
    } catch (_) {}
  }

  // -------------------------------------------------------------- location
  Future<void> _initLocation({bool request = true}) async {
    _serviceSub ??= Geolocator.getServiceStatusStream().listen((s) {
      if (!mounted) return;
      setState(() => _serviceOn = s == ServiceStatus.enabled);
      if (_serviceOn) _startPositionStream();
    });
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied && request) {
      perm = await Geolocator.requestPermission();
    }
    if (!mounted) return;
    setState(() {
      _serviceOn = serviceOn;
      _hasPermission =
          perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always;
      _deniedForever = perm == LocationPermission.deniedForever;
    });
    if (_hasPermission && serviceOn) _startPositionStream();
  }

  void _startPositionStream() {
    _posSub?.cancel();
    _posSub =
        Geolocator.getPositionStream(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 0,
            intervalDuration: const Duration(seconds: 1),
          ),
        ).listen(
          (p) {
            if (!mounted) return;
            setState(() => _pos = p);
            final now = DateTime.now();
            if (now.difference(_lastSaved).inSeconds >= 30) {
              _lastSaved = now;
              LocalStore.saveLastLocation(p.latitude, p.longitude);
            }
          },
          onError: (Object e) {
            if (!mounted) return;
            if (e is LocationServiceDisabledException) {
              setState(() => _serviceOn = false);
            }
          },
        );
  }

  Future<void> _fixLocation() async {
    if (_deniedForever) {
      await Geolocator.openAppSettings();
    } else if (!_hasPermission) {
      await _initLocation();
    } else if (!_serviceOn) {
      await Geolocator.openLocationSettings();
    }
  }

  double get _maxAccuracy =>
      ref.read(appConfigProvider).value?.maxGpsAccuracyM ?? 100;

  GpsGate get _gate => evaluateGps(
    hasPermission: _hasPermission,
    serviceEnabled: _serviceOn,
    accuracyM: _pos?.accuracy,
    isMocked: _pos?.isMocked ?? false,
    maxAccuracyM: _maxAccuracy,
  );

  String _gateText(GpsGate g) {
    final acc = _pos?.accuracy.round() ?? 0;
    return switch (g) {
      GpsGate.noPermission => S.gpsNoPermission,
      GpsGate.serviceOff => S.gpsServiceOff,
      GpsGate.waiting => S.gpsWaiting,
      GpsGate.mocked => S.gpsMocked,
      GpsGate.inaccurate => S.gpsInaccurate(acc, _maxAccuracy.round()),
      GpsGate.ok => S.gpsOk(acc),
    };
  }

  // ----------------------------------------------------------------- shoot
  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _shoot() async {
    final ctrl = _ctrl;
    if (_busy || ctrl == null || !ctrl.value.isInitialized) return;
    tapHaptic();
    if (_gate != GpsGate.ok) {
      _snack(_gateText(_gate));
      return;
    }
    setState(() => _busy = true);
    try {
      if (!await LocalStore.locationNoticeSeen()) {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text(S.locationNoticeTitle),
            content: const Text(S.locationNotice),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(S.understood),
              ),
            ],
          ),
        );
        await LocalStore.setLocationNoticeSeen();
        if (!mounted) return;
        if (_gate != GpsGate.ok) {
          _snack(_gateText(_gate));
          return;
        }
      }

      final pos = _pos!;
      final takenAt = DateTime.now(); // shutter time (SPEC 6.3)
      final file = await ctrl.takePicture();
      LocalStore.saveLastLocation(pos.latitude, pos.longitude);
      if (!mounted) return;
      final posted = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ComposeScreen(
            filePath: file.path,
            lat: pos.latitude,
            lng: pos.longitude,
            accuracyM: pos.accuracy,
            takenAt: takenAt,
          ),
        ),
      );
      if (posted == true && mounted) context.pop(true);
    } catch (_) {
      if (mounted) _snack(S.cameraError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------------- UI
  @override
  Widget build(BuildContext context) {
    final gate = _gate;
    final ok = gate == GpsGate.ok;
    final ctrl = _ctrl;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => context.pop(false),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      _flashOn ? Icons.flash_on : Icons.flash_off,
                      color: Colors.white,
                    ),
                    onPressed: _toggleFlash,
                  ),
                ],
              ),
            ),
            const Spacer(),
            AspectRatio(
              aspectRatio: 1,
              child: ClipRect(
                child: _cameraError != null
                    ? _CameraMessage(
                        text: _cameraError!,
                        showSettings: _cameraError == S.cameraNoPermission,
                      )
                    : (ctrl == null || !ctrl.value.isInitialized)
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: 100,
                          height: 100 * ctrl.value.aspectRatio,
                          child: CameraPreview(ctrl),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: ok ? null : _fixLocation,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.place,
                      size: 18,
                      color: ok ? Colors.greenAccent : Colors.orangeAccent,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _gateText(gate),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: ok ? Colors.white : Colors.orangeAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!ok &&
                (gate == GpsGate.noPermission || gate == GpsGate.serviceOff))
              TextButton(
                onPressed: _fixLocation,
                child: Text(
                  _deniedForever || gate == GpsGate.serviceOff
                      ? S.openSettings
                      : S.allowLocation,
                ),
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 32),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const SizedBox(width: 48),
                  PressScale(
                    child: _ShutterButton(
                      enabled: ok && ctrl != null && !_busy,
                      busy: _busy,
                      onTap: _shoot,
                    ),
                  ),
                  IconButton(
                    iconSize: 32,
                    icon: const Icon(
                      Icons.cameraswitch_outlined,
                      color: Colors.white,
                    ),
                    onPressed: _cameras.length > 1 ? _switchCamera : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({
    required this.enabled,
    required this.busy,
    required this.onTap,
  });

  final bool enabled;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 5),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: enabled ? Colors.white : Colors.white24,
          ),
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              : null,
        ),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({required this.text, required this.showSettings});
  final String text;
  final bool showSettings;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.no_photography_outlined,
            color: Colors.white70,
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(color: Colors.white)),
          if (showSettings)
            TextButton(
              onPressed: Geolocator.openAppSettings,
              child: const Text(S.openSettings),
            ),
        ],
      ),
    );
  }
}
