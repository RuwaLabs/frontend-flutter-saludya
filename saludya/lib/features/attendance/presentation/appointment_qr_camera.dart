import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/design/saludya_palette.dart';
import '../application/stable_qr_scan.dart';
import '../domain/arrival_scan_input.dart';

class AppointmentQrCamera extends StatefulWidget {
  const AppointmentQrCamera({
    super.key,
    required this.onRead,
    required this.paused,
  });
  final ValueChanged<String> onRead;
  final bool paused;
  @override
  State<AppointmentQrCamera> createState() => _AppointmentQrCameraState();
}

class _AppointmentQrCameraState extends State<AppointmentQrCamera>
    with WidgetsBindingObserver {
  final _stableScan = StableQrScan();
  final _camera = MobileScannerController(
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.unrestricted,
    cameraResolution: const Size(1280, 720),
    autoZoom: true,
  );
  bool _foreground = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_syncCamera()),
    );
  }

  Future<void> _syncCamera() async {
    try {
      if (!mounted || widget.paused || !_foreground) {
        await _camera.stop();
      } else {
        await _camera.start();
      }
    } on MobileScannerException {
      /* The camera error view offers the manual fallback. */
    }
  }

  @override
  void didUpdateWidget(covariant AppointmentQrCamera oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paused != widget.paused) {
      _stableScan.reset();
      unawaited(_syncCamera());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _stableScan.reset();
    unawaited(_syncCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_camera.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      height: 280,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _camera,
            onDetect: (capture) {
              if (widget.paused || !_foreground || !mounted) return;
              String? candidate;
              for (final barcode in capture.barcodes) {
                final value = barcode.rawValue;
                if (value == null) continue;
                try {
                  candidate = ArrivalScanInput.parse(value).value;
                  break;
                } on FormatException {
                  // An unrelated QR should not stop the camera or show an error.
                }
              }
              final confirmed = _stableScan.observe(candidate, DateTime.now());
              if (confirmed != null) widget.onRead(confirmed);
            },
            errorBuilder: (context, error) => ColoredBox(
              color: SaludYaPalette.selected,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.no_photography_outlined, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        error.errorCode ==
                                MobileScannerErrorCode.permissionDenied
                            ? 'Permite el acceso a la cámara en los ajustes del dispositivo o ingresa el código de reserva.'
                            : 'No se pudo abrir la cámara. Puedes ingresar el código de reserva.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 16,
            right: 16,
            bottom: 12,
            child: Text(
              'Mantén el QR centrado un segundo',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
