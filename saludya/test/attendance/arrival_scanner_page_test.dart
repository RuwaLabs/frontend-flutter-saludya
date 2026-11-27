import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saludya/features/attendance/presentation/arrival_scanner_page.dart';
import 'package:saludya/features/operations/domain/operations_models.dart';

import 'arrival_scan_test.dart' as fixture;

void main() {
  late fixture.ScanRepository repo;
  late ArrivalReceipt? returned;
  late int completions;
  late ValueChanged<String> emit;
  setUp(() {
    repo = fixture.ScanRepository();
    returned = null;
    completions = 0;
  });
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                returned = await Navigator.of(context).push<ArrivalReceipt>(
                  MaterialPageRoute(
                    builder: (_) => ArrivalScannerPage(
                      repository: repo,
                      cameraBuilder: (context, onRead, paused) {
                        emit = onRead;
                        return const SizedBox(
                          height: 120,
                          child: Center(child: Text('Vista de cámara')),
                        );
                      },
                    ),
                  ),
                );
                completions++;
              },
              child: const Text('Abrir lector'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir lector'));
    await tester.pumpAndSettle();
  }

  testWidgets('scan completes once after backend confirmation', (tester) async {
    await open(tester);
    emit(fixture.token);
    emit(fixture.token);
    await tester.pumpAndSettle();
    expect(repo.qrCalls, 1);
    expect(returned, fixture.receipt);
    expect(completions, 1);
  });
  testWidgets('camera-independent manual fallback registers the booking', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Ingresar código manualmente'));
    await tester.pumpAndSettle();
    expect(find.text('Vista de cámara'), findsNothing);
    await tester.enterText(find.byType(TextField), 'sal-ab12cd34ef');
    await tester.tap(find.text('Validar código'));
    await tester.pumpAndSettle();
    expect(repo.codeCalls, 1);
    expect(repo.submitted, 'SAL-AB12CD34EF');
    expect(returned, fixture.receipt);
  });
  testWidgets('invalid scan stays on reader until explicit retry', (
    tester,
  ) async {
    await open(tester);
    emit('https://example.test/not-an-appointment');
    await tester.pumpAndSettle();
    expect(
      find.text('Este QR no contiene una reserva de SaludYa.'),
      findsOneWidget,
    );
    expect(completions, 0);
    expect(repo.qrCalls, 0);
    await tester.tap(find.text('Volver a escanear'));
    await tester.pumpAndSettle();
    emit(fixture.token);
    await tester.pumpAndSettle();
    expect(returned, fixture.receipt);
  });
  testWidgets(
    'expired session does not show confirmation or close the reader',
    (tester) async {
      repo.failure = const ApiFailure(401, 'Unauthorized');
      await open(tester);
      emit(fixture.token);
      await tester.pumpAndSettle();
      expect(
        find.text('Tu sesión venció. Vuelve a iniciar sesión.'),
        findsOneWidget,
      );
      expect(completions, 0);
      expect(returned, isNull);
    },
  );
  testWidgets('cancel does not submit a check-in', (tester) async {
    await open(tester);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(returned, isNull);
    expect(repo.qrCalls + repo.codeCalls, 0);
  });
  testWidgets('system back is blocked while validating a scan', (tester) async {
    repo.pending = Completer<ArrivalReceipt>();
    await open(tester);
    emit(fixture.token);
    await tester.pump();
    await tester.pageBack();
    await tester.pump();
    expect(find.text('Validando la llegada…'), findsOneWidget);
    expect(completions, 0);
    repo.pending!.complete(fixture.receipt);
    await tester.pumpAndSettle();
    expect(completions, 1);
  });
}
