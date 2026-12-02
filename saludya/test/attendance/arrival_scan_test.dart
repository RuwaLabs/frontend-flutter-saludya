import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:saludya/features/attendance/domain/arrival_scan_input.dart';
import 'package:saludya/features/attendance/application/arrival_scan_controller.dart';
import 'package:saludya/features/operations/domain/operations_models.dart';
import 'package:saludya/features/operations/domain/operations_repository.dart';
import 'package:saludya/features/operations/infrastructure/operations_repository_impl.dart';
import 'package:saludya/features/operations/infrastructure/remote/operations_api.dart';

const token = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIyMSJ9.dGVzdA';
const receipt = ArrivalReceipt(
  checkInId: 18,
  appointmentId: 21,
  queueEntryId: 22,
  position: 1,
  totalInQueue: 2,
);
const response =
    '{"checkInId":18,"appointmentId":21,"queueEntryId":22,"position":1,"totalInQueue":2,"status":"VALID"}';

class ScanRepository implements OperationsRepository {
  int qrCalls = 0;
  int codeCalls = 0;
  String? submitted;
  ApiFailure? failure;
  Completer<ArrivalReceipt>? pending;
  @override
  Future<ArrivalReceipt> registerArrivalQr(String qrToken) async {
    qrCalls++;
    submitted = qrToken;
    if (failure != null) throw failure!;
    return pending?.future ?? receipt;
  }

  @override
  Future<ArrivalReceipt> registerArrival(String bookingCode) async {
    codeCalls++;
    submitted = bookingCode;
    if (failure != null) throw failure!;
    return pending?.future ?? receipt;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Kotlin and backend QR formats', () {
    test('normalizes current and legacy reservation codes', () {
      expect(
        ArrivalScanInput.parse(' sal-ab12cd34ef ').value,
        'SAL-AB12CD34EF',
      );
      expect(
        ArrivalScanInput.parse('SY-261006-0142').kind,
        ArrivalScanKind.bookingCode,
      );
    });
    test('forwards signed token unchanged without trusting its claims', () {
      final input = ArrivalScanInput.parse(' $token ');
      expect(input.kind, ArrivalScanKind.signedToken);
      expect(input.value, token);
      expect(input.toString(), isNot(contains(token)));
    });
    for (final value in [
      '',
      ' ',
      'https://example.test/qr',
      '{"appointmentId":21}',
      'SAL-12',
      'abc.def',
      'x' * 4097,
    ]) {
      test(
        'rejects unsupported input ${value.length}',
        () =>
            expect(() => ArrivalScanInput.parse(value), throwsFormatException),
      );
    }
    test(
      'manual field does not accept signed tokens',
      () => expect(
        () => ArrivalScanInput.parse(token, manual: true),
        throwsFormatException,
      ),
    );
  });
  group('scan state', () {
    test(
      'repeated frames submit once while pending and once after success',
      () async {
        final repo = ScanRepository()..pending = Completer<ArrivalReceipt>();
        final controller = ArrivalScanController(repo);
        final first = controller.submit(token);
        await controller.submit(token);
        expect(repo.qrCalls, 1);
        expect(controller.busy, isTrue);
        repo.pending!.complete(receipt);
        await first;
        await controller.submit(token);
        expect(repo.qrCalls, 1);
        expect(controller.receipt, receipt);
        controller.dispose();
      },
    );
    test(
      'Kotlin reservation-code QR uses the manual backend contract',
      () async {
        final repo = ScanRepository();
        final controller = ArrivalScanController(repo);
        await controller.submit(' sal-ab12cd34ef ');
        expect(repo.codeCalls, 1);
        expect(repo.qrCalls, 0);
        expect(repo.submitted, 'SAL-AB12CD34EF');
        controller.dispose();
      },
    );
    test('unknown QR is ignored without pausing the next scan', () async {
      final repo = ScanRepository();
      final controller = ArrivalScanController(repo);
      await controller.submit('https://example.test/qr');
      expect(controller.error, isNull);
      expect(controller.paused, isFalse);
      expect(repo.qrCalls + repo.codeCalls, 0);
      await controller.submit(token);
      expect(repo.qrCalls, 1);
      controller.dispose();
    });
    test('invalid manual code still explains how to correct it', () async {
      final repo = ScanRepository();
      final controller = ArrivalScanController(repo);
      await controller.submit('bad', manual: true);
      expect(controller.error, contains('Ingresa el código de reserva'));
      expect(repo.qrCalls + repo.codeCalls, 0);
      controller.dispose();
    });
    for (final status in [0, 400, 401, 403, 404, 409, 500]) {
      test(
        'HTTP $status is not a confirmed arrival and does not retry automatically',
        () async {
          final repo = ScanRepository()
            ..failure = ApiFailure(status, 'Invalid or expired QR token');
          final controller = ArrivalScanController(repo);
          await controller.submit(token);
          await controller.submit(token);
          expect(controller.receipt, isNull);
          expect(controller.error, isNotEmpty);
          expect(repo.qrCalls, 1);
          repo.failure = null;
          controller.retry();
          await controller.submit(token);
          expect(repo.qrCalls, 2);
          expect(controller.receipt, receipt);
          controller.dispose();
        },
      );
    }
    test('late server response after disposal is ignored safely', () async {
      final repo = ScanRepository()..pending = Completer<ArrivalReceipt>();
      final controller = ArrivalScanController(repo);
      final pending = controller.submit(token);
      controller.dispose();
      repo.pending!.complete(receipt);
      await pending;
      expect(controller.receipt, isNull);
    });
  });
  group('HTTP contracts', () {
    OperationsRepositoryImpl repository(http.Client client) =>
        OperationsRepositoryImpl(
          api: OperationsApi(
            baseUrl: 'https://api.example.test/api/v1',
            tokenProvider: () async => 'staff-session',
            client: client,
          ),
        );
    test('signed QR posts original token with staff session', () async {
      final repo = repository(
        MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/v1/check-ins/qr');
          expect(request.headers['Authorization'], 'Bearer staff-session');
          expect(jsonDecode(request.body), {'qrToken': token});
          return http.Response(response, 201);
        }),
      );
      expect((await repo.registerArrivalQr(token)).appointmentId, 21);
    });
    test(
      'booking code QR posts the normalized code to the existing endpoint',
      () async {
        final repo = repository(
          MockClient((request) async {
            expect(request.url.path, '/api/v1/check-ins/code');
            expect(jsonDecode(request.body), {'bookingCode': 'SAL-AB12CD34EF'});
            return http.Response(response, 201);
          }),
        );
        expect((await repo.registerArrival(' sal-ab12cd34ef ')).checkInId, 18);
      },
    );
    test('QR failure never falls back to code registration', () async {
      var calls = 0;
      final repo = repository(
        MockClient((request) async {
          calls++;
          expect(request.url.path, '/api/v1/check-ins/qr');
          return http.Response(
            '{"message":"Invalid or expired QR token"}',
            400,
          );
        }),
      );
      await expectLater(
        repo.registerArrivalQr(token),
        throwsA(isA<ApiFailure>()),
      );
      expect(calls, 1);
    });
    for (final body in [
      '{}',
      '{"checkInId":0}',
      '[]',
      response.replaceFirst('"position":1', '"position":3'),
    ]) {
      test('incomplete response is not accepted ${body.length}', () async {
        final repo = repository(
          MockClient((_) async => http.Response(body, 201)),
        );
        await expectLater(
          repo.registerArrivalQr(token),
          throwsA(isA<ApiFailure>()),
        );
      });
    }
    test('receipt resolves the actual appointment block rather than selected UI block', () async {
      final paths = <String>[];
      final repo = repository(
        MockClient((request) async {
          paths.add(request.url.path);
          return http.Response(
            request.url.path.endsWith('/appointments/21')
                ? '{"id":21,"timeSlotId":9}'
                : '{"id":9,"doctorId":3,"date":"2026-11-27","startHour":"10:00:00","endHour":"10:30:00","room":"02","maxCapacity":8,"currentBookings":2,"status":"AVAILABLE"}',
            200,
          );
        }),
      );
      expect((await repo.getArrivalBlock(21)).id, 9);
      expect(paths, ['/api/v1/appointments/21', '/api/v1/time-slots/9']);
    });
  });
}
