import 'package:flutter/material.dart';

import '../../../core/design/saludya_palette.dart';
import '../../operations/domain/operations_models.dart';
import '../../operations/domain/operations_repository.dart';
import '../application/arrival_scan_controller.dart';
import 'appointment_qr_camera.dart';

typedef ArrivalCameraBuilder = Widget Function(
  BuildContext context,
  ValueChanged<String> onRead,
  bool paused,
);

class ArrivalScannerPage extends StatefulWidget {
  const ArrivalScannerPage({
    super.key,
    required this.repository,
    this.cameraBuilder,
  });
  final OperationsRepository repository;
  final ArrivalCameraBuilder? cameraBuilder;
  @override
  State<ArrivalScannerPage> createState() => _ArrivalScannerPageState();
}

class _ArrivalScannerPageState extends State<ArrivalScannerPage> {
  late final _controller = ArrivalScanController(widget.repository);
  final _code = TextEditingController();
  bool _manual = false;
  bool _returned = false;
  @override
  void initState() {
    super.initState();
    _controller.addListener(_complete);
  }

  void _complete() {
    final receipt = _controller.receipt;
    if (receipt == null || _returned || !mounted) return;
    _returned = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop<ArrivalReceipt>(receipt);
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_complete);
    _controller.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => PopScope(
      canPop: !_controller.busy,
      child: Scaffold(
        backgroundColor: SaludYaPalette.background,
        appBar: AppBar(title: const Text('Registrar llegada')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Escanea el QR de la cita del paciente',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pide al paciente que abra el QR de su reserva en SaludYa. La llegada se confirma al validar la cita con el establecimiento.',
              ),
              const SizedBox(height: 20),
              if (!_manual)
                widget.cameraBuilder?.call(
                      context,
                      (value) => _controller.submit(value),
                      _controller.paused,
                    ) ??
                    AppointmentQrCamera(
                      onRead: (value) => _controller.submit(value),
                      paused: _controller.paused,
                    ),
              if (_manual)
                TextField(
                  controller: _code,
                  enabled: !_controller.busy,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 32,
                  decoration: const InputDecoration(
                    labelText: 'Código de reserva',
                    hintText: 'SAL-AB12CD34EF',
                    border: OutlineInputBorder(),
                  ),
                ),
              const SizedBox(height: 16),
              if (_controller.busy)
                const Column(
                  children: [
                    LinearProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Validando la llegada…'),
                  ],
                ),
              if (_controller.error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _controller.error!,
                    style: const TextStyle(color: SaludYaPalette.absent),
                  ),
                ),
              if (_controller.error != null)
                OutlinedButton(
                  onPressed: _controller.retry,
                  child: Text(
                    _manual ? 'Corregir código' : 'Volver a escanear',
                  ),
                ),
              if (_manual && !_controller.paused)
                FilledButton(
                  onPressed: () => _controller.submit(_code.text, manual: true),
                  child: const Text('Validar código'),
                ),
              TextButton.icon(
                onPressed: _controller.busy
                    ? null
                    : () {
                        _controller.retry();
                        setState(() => _manual = !_manual);
                      },
                icon: Icon(_manual ? Icons.qr_code_scanner : Icons.keyboard),
                label: Text(
                  _manual
                      ? 'Escanear QR de la cita'
                      : 'Ingresar código manualmente',
                ),
              ),
              if (!_controller.busy)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
