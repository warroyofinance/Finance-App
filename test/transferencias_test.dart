import 'package:finanzas_flutter/main.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:finanzas_flutter/screens/escritorio/menu_lateral.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'inicio_test.dart' show storeDeEjemplo;

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  test('una transferencia se guarda y se lee igual', () {
    final m = Movimiento(
      id: '1',
      tipo: TipoMovimiento.egreso,
      monto: 7500,
      categoria: 'Comida',
      fecha: DateTime(2026, 10, 6),
      transferencia: const Transferencia(
        medio: MedioTransferencia.sinpe,
        nombre: 'María Solís',
        telefono: '8888-0000',
      ),
    );
    final leido = Movimiento.fromJson(m.toJson());
    expect(leido.transferencia?.medio, MedioTransferencia.sinpe);
    expect(leido.transferencia?.nombre, 'María Solís');
    expect(leido.transferencia?.telefono, '8888-0000');
    expect(leido.copiar(monto: 8000).transferencia?.nombre, 'María Solís');
    // Los movimientos de antes no tienen transferencia.
    final viejo = Movimiento.fromJson({...m.toJson()}..remove('transferencia'));
    expect(viejo.transferencia, isNull);
  });

  testWidgets('registra un SINPE enviado y una transferencia recibida; el comprobante se abre', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await storeDeEjemplo();
    final disponible = store.disponible;
    final gastos = store.egresosMes;
    await tester.pumpWidget(FinanzasApp(store: store));
    await tester.pumpAndSettle();

    // SINPE Móvil enviado: cuenta como gasto.
    await tester.tap(find.byTooltip('Registrar movimiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transferencia'));
    await tester.pumpAndSettle();
    expect(find.text('SINPE Móvil'), findsOneWidget);
    expect(find.text('Método de Pago'), findsNothing);
    await tester.enterText(find.widgetWithText(TextFormField, 'Monto'), '7500');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del Contacto'),
      'María Solís',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Teléfono'), '8888-0000');
    await tester.enterText(find.widgetWithText(TextFormField, 'Descripción'), 'Parte del almuerzo');
    await tester.tap(find.text('Registrar').last);
    await tester.pumpAndSettle();
    final sinpe = store.todos.firstWhere((m) => m.transferencia != null);
    expect(sinpe.tipo, TipoMovimiento.egreso);
    expect(sinpe.metodo, 'SINPE Móvil');
    expect(sinpe.transferencia!.telefono, '8888-0000');
    expect(store.egresosMes, gastos + 7500);
    expect(store.disponible, disponible - 7500);

    // Transferencia bancaria recibida: cuenta como ingreso.
    await tester.tap(find.byTooltip('Registrar movimiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transferencia'));
    await tester.pumpAndSettle();
    // El contacto usado antes aparece para elegirlo rápido.
    expect(find.text('María Solís'), findsOneWidget);
    await tester.tap(find.text('Transferencia Bancaria'));
    await tester.tap(find.text('Recibido'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Monto'), '20000');
    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre del Titular'), 'José Vargas');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Cuenta IBAN'),
      'cr05015202001026284066',
    );
    await tester.tap(find.text('Registrar').last);
    await tester.pumpAndSettle();
    final banco = store.todos.firstWhere(
      (m) => m.transferencia?.medio == MedioTransferencia.bancaria,
    );
    expect(banco.tipo, TipoMovimiento.ingreso);
    expect(banco.transferencia!.iban, 'CR05015202001026284066');
    expect(store.disponible, disponible - 7500 + 20000);

    // Movimientos → Transferencias → comprobante.
    await tester.tap(
      find.descendant(of: find.byType(MenuLateral), matching: find.text('Movimientos')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transferencias (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SINPE a María Solís'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle del Movimiento'), findsOneWidget);
    expect(find.text('SINPE Móvil · Enviado'), findsOneWidget);
    expect(find.textContaining('Le has enviado 1 vez este año'), findsOneWidget);
    expect(find.text('Parte del almuerzo'), findsOneWidget);

    // Duplicar crea otro igual con la fecha de hoy.
    await tester.tap(find.text('Duplicar'));
    await tester.pumpAndSettle();
    expect(store.todos.where((m) => m.transferencia?.nombre == 'María Solís').length, 2);
    expect(find.text('Detalle del Movimiento'), findsNothing);

    // Editar desde el comprobante abre el formulario ya en Transferencia.
    await tester.tap(find.text('Transferencia de José Vargas'));
    await tester.pumpAndSettle();
    expect(find.text('Remitente'), findsOneWidget);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Editar Movimiento'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Cuenta IBAN'), findsOneWidget);
  });
}
