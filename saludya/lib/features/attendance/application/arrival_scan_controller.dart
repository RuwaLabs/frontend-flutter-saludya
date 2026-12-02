import 'package:flutter/foundation.dart';

import '../../operations/domain/operations_models.dart';
import '../../operations/domain/operations_repository.dart';
import '../domain/arrival_scan_input.dart';

class ArrivalScanController extends ChangeNotifier {
  ArrivalScanController(this.repository);
  final OperationsRepository repository;
  bool busy = false;
  String? error;
  ArrivalReceipt? receipt;
  bool _disposed = false;
  bool get paused => busy || error != null || receipt != null;

  Future<void> submit(String value, {bool manual = false}) async {
    if (_disposed || paused) return;
    final ArrivalScanInput input;
    try {
      input = ArrivalScanInput.parse(value, manual: manual);
    } on FormatException catch (failure) {
      if (manual) {
        error = failure.message;
        notifyListeners();
      }
      return;
    }
    busy = true;
    notifyListeners();
    try {
      final result = input.kind == ArrivalScanKind.signedToken
          ? await repository.registerArrivalQr(input.value)
          : await repository.registerArrival(input.value);
      if (!_disposed) receipt = result;
    } on FormatException catch (failure) {
      if (!_disposed) error = failure.message;
    } on ApiFailure catch (failure) {
      if (!_disposed) error = _message(failure);
    } catch (_) {
      if (!_disposed) error = 'No se pudo confirmar la llegada. Revisa la cola antes de reintentar.';
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  String _message(ApiFailure failure) {
    final text = failure.message.toLowerCase();
    if (failure.statusCode == 401) {
      return 'Tu sesión venció. Vuelve a iniciar sesión.';
    }
    if (failure.statusCode == 403) {
      return 'Tu cuenta no tiene permiso para registrar llegadas.';
    }
    if (failure.statusCode == 409) {
      return 'La cita ya tiene una llegada registrada o cambió de estado. Revisa la cola.';
    }
    if (failure.statusCode == 404) {
      return 'No se encontró la reserva. Revisa el código de la cita.';
    }
    if (failure.statusCode == 400) {
      if (text.contains('tolerance') ||
          text.contains('window') ||
          text.contains('horario')) {
        return 'La llegada está fuera del horario permitido para esta cita.';
      }
      return 'El QR o código no es válido, venció o la cita ya no permite registrar la llegada.';
    }
    return 'No se pudo confirmar la llegada. Revisa tu conexión y la cola antes de reintentar.';
  }

  void retry() {
    if (_disposed || busy || receipt != null) return;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
