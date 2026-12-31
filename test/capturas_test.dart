@Tags(['capturas'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:finanzas_flutter/cashew/teclado_monto.dart';
import 'package:finanzas_flutter/widgets/movimiento_detalle.dart';
import 'package:finanzas_flutter/widgets/movimiento_tile.dart';
import 'package:finanzas_flutter/main.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:finanzas_flutter/util/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:finanzas_flutter/data/finanzas_store.dart';
import 'package:finanzas_flutter/screens/paginas.dart';

import 'inicio_test.dart' show irA, storeDeEjemplo;

/// Capturas de pantalla con las letras e íconos reales, para revisar el diseño.
///   flutter test test/capturas_test.dart --tags capturas
/// Quedan en build/capturas/.
Future<void> _cargarLetras() async {
  Future<void> cargar(String familia, List<String> archivos) async {
    final l = FontLoader(familia);
    for (final a in archivos) {
      final bytes = File(a).readAsBytesSync();
      l.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await l.load();
  }

  await cargar('DMSans', [
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'assets/fonts/DMSans-$p.ttf',
  ]);
  await cargar('SpaceGrotesk', [
    for (final p in ['Medium', 'SemiBold', 'Bold']) 'assets/fonts/SpaceGrotesk-$p.ttf',
  ]);
  final flutter = Platform.environment['FLUTTER_ROOT'] ?? r'D:\flutter';
  await cargar('MaterialIcons', [
    '$flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
  ]);
}

Future<void> _capturar(WidgetTester tester, String nombre) async {
  final raiz = tester.binding.rootElement!.renderObject! as RenderView;
  final capa = raiz.debugLayer! as OffsetLayer;
  // La capa raíz ya está en pixeles físicos.
  final imagen = await tester.runAsync(() => capa.toImage(Offset.zero & tester.view.physicalSize));
  final png = await tester.runAsync(() => imagen!.toByteData(format: ui.ImageByteFormat.png));
  Directory('build/capturas').createSync(recursive: true);
  File('build/capturas/$nombre.png').writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    await _cargarLetras();
  });

  for (final tema in TemaApp.values) {
    testWidgets('captura escritorio ${tema.name}', (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await storeDeEjemplo();
      await store.setNombreUsuario('Aarón Chacón');
      await store.setTema(tema);
      await tester.pumpWidget(FinanzasApp(store: store));
      await tester.pumpAndSettle();
      await _capturar(tester, 'escritorio-${tema.name}');
      if (tema == TemaApp.verde) {
        await tester.tap(find.byTooltip('Registrar movimiento'));
        await tester.pumpAndSettle();
        await _capturar(tester, 'escritorio-registrar');
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.settings_outlined).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tema de la App'));
      await tester.pumpAndSettle();
      await _capturar(tester, 'escritorio-config-${tema.name}');
    });
  }

  for (final (nombre, tamano, dpr) in const [
    ('inicio-escritorio', Size(1440, 940), 1.0),
    ('inicio-telefono', Size(393, 852), 2.0),
  ]) {
    testWidgets('captura $nombre', (tester) async {
      tester.view.physicalSize = tamano * dpr;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final store = await storeDeEjemplo();
      await store.setNombreUsuario('Aarón Chacón');
      for (final (monto, cat, desc, metodo) in const [
        (18450.0, 'Comida', 'Supermercado', null),
        (7500.0, 'Otros gastos', 'SINPE a María Solís', 'SINPE Móvil'),
        (27300.0, 'Servicios', 'Recibo de electricidad', null),
      ]) {
        await store.guardarMovimiento(
          Movimiento(
            id: nuevoId(),
            tipo: TipoMovimiento.egreso,
            monto: monto,
            categoria: cat,
            fecha: DateTime.now(),
            descripcion: desc,
            metodo: metodo,
          ),
        );
      }
      await tester.pumpWidget(FinanzasApp(store: store));
      await tester.pumpAndSettle();
      await _capturar(tester, nombre);
      // Lo de abajo del Inicio (el teléfono se desplaza).
      if (tamano.width < 720) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
        await tester.pumpAndSettle();
        await _capturar(tester, '$nombre-abajo');
        await tester.tap(find.byTooltip('Más'));
        await tester.pumpAndSettle();
        await _capturar(tester, '$nombre-mas');
        await tester.tap(find.text('Editar'));
        await tester.pumpAndSettle();
        await _capturar(tester, '$nombre-editar');
      }
    });
  }
  for (final (nombre, tamano, dpr) in const [
    ('transferencia-escritorio', Size(1440, 1000), 1.0),
    ('transferencia-telefono', Size(393, 852), 2.0),
  ]) {
    testWidgets('captura $nombre', (tester) async {
      tester.view.physicalSize = tamano * dpr;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final store = await storeDeEjemplo();
      await store.guardarMovimiento(
        Movimiento(
          id: nuevoId(),
          tipo: TipoMovimiento.egreso,
          monto: 7500,
          categoria: 'Comida',
          fecha: DateTime.now(),
          descripcion: 'Parte del almuerzo',
          metodo: 'SINPE Móvil',
          transferencia: const Transferencia(
            medio: MedioTransferencia.sinpe,
            nombre: 'María Solís',
            telefono: '8888-0000',
          ),
        ),
      );
      await tester.pumpWidget(FinanzasApp(store: store));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SINPE a María Solís').first);
      await tester.pumpAndSettle();
      await _capturar(tester, '$nombre-comprobante');
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      await _capturar(tester, '$nombre-form');
      // Editar cierra el comprobante; al cancelar se vuelve al Inicio.
      await tester.ensureVisible(find.text('Cancelar'));
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Registrar movimiento').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transferencia'));
      await tester.pumpAndSettle();
      await _capturar(tester, '$nombre-nuevo');
    });
  }

  // Todas las páginas (con los datos reales si se indica ARCHIVO_FINANZAS), para revisar.
  for (final (nombre, tamano, dpr) in const [
    ('pag-escritorio', Size(1440, 1000), 1.0),
    ('pag-telefono', Size(393, 852), 2.0),
  ]) {
    testWidgets('captura páginas $nombre', (tester) async {
      tester.view.physicalSize = tamano * dpr;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final archivo = Platform.environment['ARCHIVO_FINANZAS'];
      final FinanzasStore store;
      if (archivo != null) {
        store = FinanzasStore()..cargando = false;
        await store.reemplazarDatos(File(archivo).readAsStringSync());
      } else {
        store = await storeDeEjemplo();
      }
      await tester.pumpWidget(FinanzasApp(store: store));
      await tester.pumpAndSettle();
      for (final p in Pagina.values) {
        if (p != Pagina.inicio) {
          await irA(tester, p.nombre, tamano);
          await tester.pumpAndSettle();
        }
        await _capturar(tester, '$nombre-${p.name}');
      }
      // Piezas de Cashew: formulario, teclado con calculadora y selección de movimientos.
      await irA(tester, 'Movimientos', tamano);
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
      await tester.longPress(filas.first);
      await tester.pumpAndSettle();
      if (filas.evaluate().length > 1) await tester.tap(filas.at(1));
      await tester.pumpAndSettle();
      await _capturar(tester, '$nombre-x-seleccion');
      await tester.tap(find.byTooltip('Quitar selección'));
      await tester.pumpAndSettle();
      await irA(tester, 'Inicio', tamano);
      await tester.tap(find.byTooltip('Registrar movimiento').first);
      await tester.pumpAndSettle();
      await _capturar(tester, '$nombre-x-formulario');
      await tester.tap(find.byTooltip('Calculadora').first);
      await tester.pumpAndSettle();
      for (final k in ['1', '5', '0', '0', '+', '2', '5', '0']) {
        await tester.tap(
          find.descendant(of: find.byType(TecladoMonto), matching: find.text(k)).first,
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await _capturar(tester, '$nombre-x-teclado');
    });
  }

  for (final (nombre, medida) in [
    ('escritorio', const Size(1200, 900)),
    ('telefono', const Size(390, 844)),
  ]) {
    testWidgets('captura diferencial $nombre', (tester) async {
      tester.view.physicalSize = medida;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await storeDeEjemplo();
      final pago = Movimiento(
        id: '99999999999999999',
        tipo: TipoMovimiento.egreso,
        monto: 2850,
        categoria: 'Servicios',
        fecha: DateTime.now(),
        descripcion: 'Steam',
      );
      await store.guardarMovimiento(pago);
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
      await tester.enterText(find.widgetWithText(TextFormField, 'Cobrado por el Banco'), '2,891.40');
      await tester.pumpAndSettle();
      await _capturar(tester, 'diferencial-$nombre');
      await tester.tap(find.text('Guardar').last);
      await tester.pumpAndSettle();
      final contexto = tester.element(find.byType(Scaffold).first);
      verMovimiento(contexto, store, pago);
      await tester.pumpAndSettle();
      await _capturar(tester, 'diferencial-detalle-$nombre');
    });
  }
}
