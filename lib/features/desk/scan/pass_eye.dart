import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// What the camera is up to.
enum EyeState {
  /// Waking up, or asking for permission.
  opening,
  open,

  /// The person said no to the camera.
  denied,

  /// There is no camera, or nothing to run it with.
  none,
}

/// Looks for passes through the camera. Whatever goes wrong with the plugin or
/// the hardware ends in [EyeState.none] and never in a crash.
class PassEye extends ChangeNotifier with WidgetsBindingObserver {
  PassEye({required this.onCode}) {
    WidgetsBinding.instance.addObserver(this);
    _codes = camera.barcodes.listen((capture) {
      for (final code in capture.barcodes) {
        if (code.rawValue case final text?) onCode(text);
      }
    }, onError: (Object _) {});
    camera.addListener(notifyListeners);
  }

  final ValueChanged<String> onCode;
  final MobileScannerController camera = MobileScannerController(
    // We start it ourselves, to catch everything that can go wrong.
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
    detectionTimeoutMs: 300,
  );
  late final StreamSubscription<BarcodeCapture> _codes;
  EyeState _state = EyeState.opening;
  bool _found = false;
  bool _gone = false;

  EyeState get state => _state;

  /// There is a picture to show, or there will be in a moment.
  bool get hasPicture =>
      _found && (_state == EyeState.open || _state == EyeState.opening);

  bool get torchOn => camera.value.torchState == TorchState.on;
  bool get hasTorch =>
      _state == EyeState.open &&
      camera.value.torchState != TorchState.unavailable;
  bool get hasTwoSides =>
      _state == EyeState.open && (camera.value.availableCameras ?? 2) > 1;

  void _be(EyeState state) {
    if (_gone) return;
    _state = state;
    notifyListeners();
  }

  /// Starts to look. Asks for permission when needed.
  Future<void> open() async {
    try {
      // Without the plugin this throws, or never answers, before anything was
      // started.
      final lenses = await camera.getSupportedLenses().timeout(
        const Duration(milliseconds: 1500),
      );
      if (_gone) return;
      _found = lenses.isNotEmpty;
      if (!_found) return _be(EyeState.none);
      if (_state != EyeState.open) _be(EyeState.opening);
      await camera.start();
      if (_gone) return;
      _be(switch (camera.value.error?.errorCode) {
        null => EyeState.open,
        MobileScannerErrorCode.permissionDenied => EyeState.denied,
        // Someone was faster. The first start goes on.
        MobileScannerErrorCode.controllerInitializing ||
        MobileScannerErrorCode.controllerAlreadyInitialized => _state,
        _ => EyeState.none,
      });
    } on Object {
      if (!camera.value.isRunning && !camera.value.isStarting) {
        _be(EyeState.none);
      }
    }
  }

  Future<void> _quietly(Future<void> Function() run) async {
    if (_gone) return;
    try {
      await run();
    } on Object {
      // The picture stays as it was.
    }
  }

  void toggleTorch() => unawaited(_quietly(camera.toggleTorch));
  void turnAround() => unawaited(_quietly(camera.switchCamera));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_state == EyeState.none) return;
    switch (state) {
      case AppLifecycleState.resumed:
        // Also when they come back from allowing the camera in the settings.
        unawaited(open());
      case AppLifecycleState.inactive:
        unawaited(_quietly(camera.stop));
      default:
        break;
    }
  }

  @override
  void dispose() {
    _gone = true;
    WidgetsBinding.instance.removeObserver(this);
    camera.removeListener(notifyListeners);
    unawaited(_codes.cancel());
    unawaited(camera.dispose().catchError((Object _) {}));
    super.dispose();
  }
}

/// What the camera sees, filling its box.
class EyeView extends StatelessWidget {
  const EyeView(this.eye, {super.key});

  final PassEye eye;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: MobileScanner(
      controller: eye.camera,
      placeholderBuilder: (_) => const SizedBox.expand(),
      errorBuilder: (_, _) => const SizedBox.expand(),
    ),
  );
}
