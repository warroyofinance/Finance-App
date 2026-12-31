import 'package:finanzas_flutter/cashew/pila_paginas.dart';
import 'package:finanzas_flutter/cashew/selector_meses.dart';
import 'package:finanzas_flutter/cashew/teclado_monto.dart';
import 'package:finanzas_flutter/main.dart';
import 'package:finanzas_flutter/widgets/movimiento_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'inicio_test.dart' show irA, storeDeEjemplo;

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  test('calculadora: orden de las operaciones y casos raros', () {
    expect(calcular('1500+250×2'), 2000);
    expect(calcular('10-4÷2'), 8);
    expect(calcular('100-30-20'), 50);
    expect(calcular('0.1+0.2'), 0.3);
    expect(calcular('1,500+'), 1500);
    expect(calcular('5÷0'), isNull);
    expect(calcular(''), isNull);
  });

  Future<dynamic> abrir(WidgetTester tester, Size t) async {
    tester.view.physicalSize = t;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await storeDeEjemplo();
    await tester.pumpWidget(FinanzasApp(store: store));
    await tester.pumpAndSettle();
    return store;
  }

  /// La lista solo construye lo visible: baja hasta la primera fila.
  Future<Finder> primeraFila(WidgetTester tester) async {
    final filas = find.byType(MovimientoTile);
    final lista = find.descendant(
      of: find.byType(TabBarView),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    for (var i = 0; i < 20 && filas.evaluate().isEmpty; i++) {
      await tester.drag(lista.first, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(filas.first);
    await tester.pumpAndSettle();
    return filas.first;
  }

  for (final t in const [Size(1400, 900), Size(400, 860)]) {
    testWidgets('teclado llena el monto (${t.width.toInt()}px)', (tester) async {
      await abrir(tester, t);
      await tester.tap(find.byTooltip('Registrar movimiento').first);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), t.width < 720 ? findsOneWidget : findsNothing);
      await tester.tap(find.byTooltip('Calculadora').first);
      await tester.pumpAndSettle();
      final teclado = find.byType(TecladoMonto);
      for (final k in ['1', '5', '0', '0', '+', '2', '5', '0']) {
        await tester.tap(find.descendant(of: teclado, matching: find.text(k)).first);
        await tester.pump();
      }
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, '1,750'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('marcar movimientos y borrarlos juntos (${t.width.toInt()}px)', (tester) async {
      final store = await abrir(tester, t);
      await irA(tester, 'Movimientos', t);
      final antes = store.todos.length as int;
      final fila = await primeraFila(tester);
      await tester.longPress(fila);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Seleccionar todos'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Eliminar seleccionados'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();
      expect(store.todos.length, lessThan(antes));
      expect(find.byTooltip('Eliminar seleccionados'), findsNothing);
    });
  }

  testWidgets('teléfono: la tira de meses cambia el mes y la fila abre el comprobante', (
    tester,
  ) async {
    const t = Size(400, 860);
    final store = await abrir(tester, t);
    await irA(tester, 'Movimientos', t);
    final fila = await primeraFila(tester);
    await tester.tap(fila);
    await tester.pumpAndSettle();
    expect(find.text('Detalle del Movimiento'), findsOneWidget);
    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    final mes = store.mes as DateTime;
    final centro = tester.getCenter(find.byType(SelectorMeses));
    await tester.tapAt(centro + const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(store.mes, DateTime(mes.year, mes.month + 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('las páginas conservan lo que tenían; tocarla de nuevo la reinicia', (tester) async {
    const t = Size(1400, 900);
    await abrir(tester, t);
    await irA(tester, 'Movimientos', t);
    await tester.enterText(find.byType(TextField).first, 'taxi');
    await irA(tester, 'Ahorros', t);
    await irA(tester, 'Movimientos', t);
    expect(find.widgetWithText(TextField, 'taxi'), findsOneWidget);
    tester.state<PilaPaginasState>(find.byType(PilaPaginas)).reiniciar();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'taxi'), findsNothing);
  });
}
