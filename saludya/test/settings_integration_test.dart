import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:saludya/features/settings/application/get_establishment_settings_use_case.dart';
import 'package:saludya/features/settings/domain/establishment_settings.dart';
import 'package:saludya/features/settings/domain/settings_repository.dart';
import 'package:saludya/features/settings/presentation/components/rule_edit_dialog.dart';
import 'package:saludya/features/settings/presentation/settings_page.dart';

void main() {
  testWidgets('keyboard submits a rule through the existing validation', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                result = await showDialog<String>(
                  context: context,
                  builder: (_) => const RuleEditDialog(
                    ruleName: 'Tolerancia',
                    currentValue: '5',
                    initialValue: '5',
                  ),
                );
              },
              child: const Text('Editar'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.byType(RuleEditDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), '12');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(result, '12');
    expect(find.byType(RuleEditDialog), findsNothing);
  });

  testWidgets('returning from capacity reloads server configuration', (
    tester,
  ) async {
    final locator = GetIt.instance;
    await locator.reset();
    final repository = _Settings();
    locator.registerSingleton<GetEstablishmentSettingsUseCase>(
      GetEstablishmentSettingsUseCase(repository: repository),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await locator.reset();
    });
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pumpAndSettle();
    expect(repository.reads, 1);
    await tester.tap(find.text('Editar →').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    expect(repository.reads, 2);
    expect(find.text('Capacidad por bloque'), findsOneWidget);
  });
}

class _Settings implements SettingsRepository {
  int reads = 0;
  @override
  Future<EstablishmentSettings> getSettings() async {
    reads++;
    return const EstablishmentSettings(
      maxCapacityPerSlot: 12,
      bookingOrderScope: BookingOrderScope.global,
      checkInToleranceMinutes: 15,
      postCallToleranceMinutes: 5,
      reassignmentResponseTimeoutMin: 5,
      bookingCutoffTime: '18:00',
      cancellationDeadlineHours: 24,
      attendanceQueueVisible: true,
    );
  }

  @override
  Future<void> updateSettings(EstablishmentSettings settings) async {}
}
