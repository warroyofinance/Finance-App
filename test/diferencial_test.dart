import 'package:finanzas_flutter/main.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'inicio_test.dart' show storeDeEjemplo;

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  test('el diferencial se registra, se corrige y se va con el pago', () async {
    final store = await storeDeEjemplo();
    final antes = store.disponible;
    final fecha = DateTime(store.mes.year, store.mes.month, 1);
    Movimiento pago(double monto) => Movimiento(
      id: 'p1',
      tipo: TipoMovimiento.egreso,
      monto: monto,
      categoria: 'Servicios',
      fecha: fecha,
      descripcion: 'Apple',
    );
    await store.guardarMovimiento(pago(886.88));
    // El banco cobró más: gasto.
    await store.guardarDiferencial(pago(886.88), 893.51);
    var d = store.diferencialDe('p1')!;
    expect(d.tipo, TipoMovimiento.egreso);
    expect(d.monto, 6.63);
    expect(d.categoria, categoriaDiferencial);
    expect(Movimiento.fromJson(d.toJson()).diferencialDe, 'p1');
    expect(store.disponible, closeTo(antes - 893.51, 0.001));
    // Cobró menos: ingreso, y sigue siendo uno solo.
    await store.guardarDiferencial(pago(886.88), 880);
    d = store.diferencialDe('p1')!;
    expect(d.tipo, TipoMovimiento.ingreso);
    expect(d.monto, 6.88);
    expect(store.todos.where((m) => m.esDiferencial).length, 1);
    // Corregir el pago mantiene lo que cobró el banco; si ya es igual, no queda diferencial.
    await store.guardarMovimiento(pago(870));
    expect(store.diferencialDe('p1')!.monto, 10);
    expect(store.disponible, closeTo(antes - 880, 0.001));
    await store.guardarMovimiento(pago(880));
    expect(store.diferencialDe('p1'), isNull);
    // Al borrar el pago se borra también.
    await store.guardarDiferencial(pago(880), 900);
    await store.eliminar('p1');
    expect(store.todos.where((m) => m.esDiferencial), isEmpty);
    expect(store.disponible, closeTo(antes, 0.001));
  });

  for (final (nombre, medida) in [
    ('computadora', const Size(1400, 1000)),
    ('teléfono', const Size(390, 844)),
  ]) {
    testWidgets('registrar un diferencial desde el botón + ($nombre)', (tester) async {
      tester.view.physicalSize = medida;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await storeDeEjemplo();
      await store.guardarMovimiento(
        Movimiento(
          id: '99999999999999999',
          tipo: TipoMovimiento.egreso,
          monto: 1000,
          categoria: 'Servicios',
          fecha: DateTime.now(),
          descripcion: 'Steam',
        ),
      );
      await tester.pumpWidget(FinanzasApp(store: store));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Registrar movimiento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Diferencial'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Steam · Hoy').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Cobrado por el Banco'), '1025.50');
      await tester.pumpAndSettle();
      expect(find.textContaining('25.50'), findsWidgets);
      await tester.tap(find.text('Guardar').last);
      await tester.pumpAndSettle();
      expect(store.diferencialDe('99999999999999999')!.monto, 25.5);
      expect(tester.takeException(), isNull);
    });
  }
}
