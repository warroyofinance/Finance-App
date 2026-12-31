import 'package:finanzas_flutter/main.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:finanzas_flutter/screens/movil/barra_movil.dart';
import 'package:finanzas_flutter/util/formato.dart';
import 'package:finanzas_flutter/util/registro_rapido.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'desbordes.dart';
import 'inicio_test.dart' show storeDeEjemplo;

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  group('Atajo del iPhone (Apple Pay)', () {
    test('lee monto, comercio y tarjeta del enlace', () {
      final r = leerRegistroRapido({
        'registrar': 'gasto',
        'monto': '₡4.500,00',
        'comercio': 'Walmart Curridabat',
        'tarjeta': 'BAC Visa',
      })!;
      expect(r.tipo, TipoMovimiento.egreso);
      expect(r.monto, 4500);
      expect(r.moneda, isNull);
      expect(r.comercio, 'Walmart Curridabat');
      expect(r.tarjeta, 'BAC Visa');
      expect(leerRegistroRapido({'registrar': 'ingreso'})!.tipo, TipoMovimiento.ingreso);
      expect(leerRegistroRapido({'otra': 'cosa'}), isNull);
    });

    test('montos como los da el iPhone', () {
      expect(leerMontoAtajo('₡4.500', dolares: false), 4500);
      expect(leerMontoAtajo('CRC 4,500.00', dolares: false), 4500);
      expect(leerMontoAtajo('₡12.345,50', dolares: false), 12345.5);
      expect(leerMontoAtajo('4500', dolares: false), 4500);
      expect(leerMontoAtajo(r'$12.99', dolares: true), 12.99);
      final usd = leerRegistroRapido({'registrar': 'gasto', 'monto': r'$12.99'})!;
      expect(usd.moneda, Moneda.dolares);
      expect(usd.monto, 12.99);
    });
  });

  testWidgets('Teléfono: barra de abajo con Inicio en el centro, "Más" y el formulario lleno '
      'desde un atajo', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await storeDeEjemplo();
    // El comercio ya tiene una compra anterior: se sugiere la misma categoría.
    await store.guardarMovimiento(
      Movimiento(
        id: nuevoId(),
        tipo: TipoMovimiento.egreso,
        monto: 3000,
        categoria: 'Transporte',
        fecha: DateTime.now(),
        descripcion: 'Uber',
      ),
    );
    registroPendiente = const RegistroRapido(
      tipo: TipoMovimiento.egreso,
      monto: 2750,
      comercio: 'Uber',
      tarjeta: 'sinpe móvil',
    );
    await tester.pumpWidget(FinanzasApp(store: store));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull, reason: 'paso formulario');
    // Se abrió el formulario lleno, para revisarlo.
    expect(find.text('Registrar Movimiento'), findsOneWidget);
    expect(find.textContaining('2,750'), findsWidgets);
    expect(find.widgetWithText(TextFormField, 'Uber'), findsOneWidget);
    expect(find.text('Transporte'), findsWidgets);
    expect(find.text('SINPE Móvil'), findsWidgets);
    final antes = store.todos.length;
    await tester.ensureVisible(find.text('Registrar').last);
    await tester.tap(find.text('Registrar').last);
    await tester.pumpAndSettle();
    expect(store.todos.length, antes + 1);
    expect(store.todos.any((m) => m.monto == 2750 && m.descripcion == 'Uber'), isTrue);
    expect(registroPendiente, isNull);

    expect(tester.takeException(), isNull, reason: 'paso inicio tras registrar');
    // Barra de abajo: Movimientos, Presupuestos y Ahorros (al empezar), Inicio y Más.
    final barra = find.byType(BarraMovil);
    expect(barra, findsOneWidget);
    await tester.tap(find.descendant(of: barra, matching: find.byTooltip('Ahorros')));
    await tester.pumpAndSettle();
    expect(find.text('Ahorros'), findsWidgets);
    expect(tester.takeException(), isNull, reason: 'paso ahorros');

    // Más: todas las páginas; Editar cambia la barra.
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    final hoja = find.byType(BottomSheet);
    expect(find.descendant(of: hoja, matching: find.text('Todas las Páginas')), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'paso mas');
    await tester.tap(find.descendant(of: hoja, matching: find.text('Editar')));
    await tester.pumpAndSettle();
    // Quitar Presupuestos y poner Apuntes.
    await tester.tap(find.descendant(of: hoja, matching: find.text('Presupuestos')).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.descendant(of: hoja, matching: find.text('Apuntes')));
    await tester.tap(find.descendant(of: hoja, matching: find.text('Apuntes')));
    await tester.pumpAndSettle();
    expect(find.text('Seleccionadas 3 de 3'), findsOneWidget);
    await tester.tap(find.descendant(of: hoja, matching: find.text('Listo')));
    await tester.pumpAndSettle();
    expect(store.barraMovil, ['movimientos', 'ahorros', 'apuntes']);
    expect(tester.takeException(), isNull, reason: 'paso editar');
    await tester.tap(find.descendant(of: hoja, matching: find.text('Sobres Bancarios')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: barra, matching: find.byTooltip('Apuntes')), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'paso sobres ${desbordes(tester)}');

    // Inicio: saldo, ocultar montos y foto que abre Configuración.
    await tester.tap(find.descendant(of: barra, matching: find.byTooltip('Inicio')));
    await tester.pumpAndSettle();
    expect(find.text('Saldo Disponible'), findsOneWidget);
    expect(find.text(dinero(store.disponibleActual)), findsOneWidget);
    await tester.tap(find.byTooltip('Ocultar saldo'));
    await tester.pumpAndSettle();
    expect(store.ocultarMontos, isTrue);
    expect(find.text(dinero(store.disponibleActual)), findsNothing);
    await tester.tap(find.byTooltip('Mostrar saldo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Perfil y configuración'));
    await tester.pumpAndSettle();
    expect(find.text('Configuración'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
