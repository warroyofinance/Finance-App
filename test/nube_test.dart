import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:finanzas_flutter/data/finanzas_store.dart';
import 'package:finanzas_flutter/data/nube.dart';
import 'package:finanzas_flutter/main.dart';
import 'package:finanzas_flutter/models/financiero.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:finanzas_flutter/util/firebase_rest.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Nube en memoria que se comporta como Firebase (cuentas + datos con token de versión).
class NubeFalsa implements ServicioNube {
  final fotos = <String, Uint8List>{};
  final cuentas = <String, (String clave, String uid)>{};
  final datos = <String, (String token, String texto)>{};
  bool sinInternet = false;
  bool sinPermiso = false;
  int subidas = 0;
  var _n = 0;

  void _revisar() {
    if (sinInternet) throw const ErrorNube('Sin conexión a internet.', sinConexion: true);
    if (sinPermiso) throw const ErrorNube('Faltan las reglas.', sinPermiso: true);
  }

  SesionNube _sesion(String correo, String uid) => SesionNube(
    uid: uid,
    correo: correo,
    idToken: 'id-$uid',
    refreshToken: 'r-$uid|$correo',
    expira: DateTime.now().add(const Duration(hours: 1)),
  );

  @override
  Future<SesionNube> registrar(String correo, String clave) async {
    if (sinInternet) throw const ErrorNube('Sin conexión a internet.', sinConexion: true);
    if (cuentas.containsKey(correo)) throw const ErrorNube('Ya existe una cuenta con ese correo.');
    final uid = 'u${cuentas.length + 1}';
    cuentas[correo] = (clave, uid);
    return _sesion(correo, uid);
  }

  @override
  Future<SesionNube> entrar(String correo, String clave) async {
    if (sinInternet) throw const ErrorNube('Sin conexión a internet.', sinConexion: true);
    final c = cuentas[correo];
    if (c == null || c.$1 != clave) throw const ErrorNube('Correo o contraseña incorrectos.');
    return _sesion(correo, c.$2);
  }

  @override
  Future<SesionNube> refrescar(String refreshToken, String correo) async {
    if (sinInternet) throw const ErrorNube('Sin conexión a internet.', sinConexion: true);
    final uid = refreshToken.substring(2).split('|').first;
    return _sesion(correo, uid);
  }

  @override
  Future<void> recuperarClave(String correo) async {}

  @override
  Future<void> subirFoto(SesionNube s, String nombre, Uint8List bytes) async {
    _revisar();
    fotos['${s.uid}/$nombre'] = bytes;
  }

  @override
  Future<Uint8List?> bajarFoto(SesionNube s, String nombre) async {
    _revisar();
    return fotos['${s.uid}/$nombre'];
  }

  @override
  Future<void> borrarFoto(SesionNube s, String nombre) async {
    _revisar();
    fotos.remove('${s.uid}/$nombre');
  }

  @override
  Future<MetaNube?> leerMeta(SesionNube s) async {
    _revisar();
    final d = datos[s.uid];
    return d == null ? null : MetaNube(token: d.$1, trozos: 1, actualizado: DateTime.now());
  }

  @override
  Future<String> bajar(SesionNube s, MetaNube meta) async {
    _revisar();
    return descomprimir(comprimir(datos[s.uid]!.$2));
  }

  @override
  Future<MetaNube> subir(
    SesionNube s,
    String texto, {
    required String? tokenEsperado,
    bool forzar = false,
  }) async {
    _revisar();
    if (!forzar && datos[s.uid]?.$1 != tokenEsperado) throw const ConflictoNube();
    final token = 't${++_n}';
    datos[s.uid] = (token, texto);
    subidas++;
    return MetaNube(token: token, trozos: 1, actualizado: DateTime.now());
  }
}

/// Una "computadora": su propia carpeta de datos, su store y su nube.
Future<(FinanzasStore, Nube)> computadora(Directory carpeta, NubeFalsa servicio) async {
  final store = FinanzasStore()..carpetaBase = (() async => carpeta);
  // Tipo de cambio fijo para que las pruebas no consulten el BCCR.
  await store.setTipoCambioManual(500);
  final nube = Nube(store: store, servicio: servicio, espera: Duration.zero);
  abiertas.add(nube);
  return (store, nube);
}

/// Nubes creadas en la prueba: se cierran al terminar para que sus temporizadores no sigan
/// escribiendo en carpetas temporales ya borradas.
final abiertas = <Nube>[];

Movimiento gasto(String id, double monto) => Movimiento(
  id: id,
  tipo: TipoMovimiento.egreso,
  monto: monto,
  categoria: 'Comida',
  fecha: DateTime(2026, 9, 30),
);

Future<void> esperarSubida() => Future<void>.delayed(const Duration(milliseconds: 80));

void main() {
  setUpAll(() => initializeDateFormatting('es'));
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('wallet_nube_'));
  tearDown(() async {
    for (final n in abiertas) {
      try {
        n.dispose();
      } catch (_) {}
    }
    abiertas.clear();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Directory pc(String nombre) =>
      Directory('${tmp.path}${Platform.pathSeparator}$nombre')..createSync(recursive: true);

  test('comprimir y huella', () {
    const texto = '{"movimientos":[{"monto":1500.5,"categoria":"Café"}]}';
    expect(descomprimir(comprimir(texto)), texto);
    expect(huella(texto), isNot(huella('$texto ')));
    expect(huella(texto), huella(texto));
    // Igual que la versión anterior con enteros de 64 bits (no da conflictos falsos al
    // actualizar), ahora también en el navegador.
    String vieja(String t) {
      var h = -3750763034362895579;
      for (final b in utf8.encode(t)) {
        h ^= b;
        h *= 0x100000001b3;
      }
      return '${h.toRadixString(16)}-${t.length}';
    }

    for (final t in ['', 'a', texto, 'ñandú ₡1,234.56 ' * 500]) {
      expect(huella(t), vieja(t));
    }
  });

  for (final (caso, contenido) in [('vacío', ''), ('a medias', '{"movimientos":[{"id":"x"')]) {
    test('archivo de datos $caso (se cerró al guardar): baja de la nube sin trabarse', () async {
      final servicio = NubeFalsa();
      final c1 = pc('pc1');
      final (s1, n1) = await computadora(c1, servicio);
      await n1.registrarse('ana@x.com', 'secreta');
      await s1.guardarMovimiento(gasto('g1', 1200));
      await esperarSubida();
      expect(servicio.datos['u1']!.$2, contains('g1'));
      n1.dispose();

      final sep = Platform.pathSeparator;
      final carpeta = '${c1.path}${sep}usuarios${sep}u1';
      File('$carpeta${sep}finanzas.json').writeAsStringSync(contenido);

      final (s2, n2) = await computadora(c1, servicio);
      expect(await n2.iniciarSesion('ana@x.com', 'secreta'), isTrue);
      expect(n2.estado, EstadoNube.lista);
      expect(n2.conflicto, isFalse);
      expect(s2.todos.map((m) => m.id), ['g1'], reason: 'se bajaron de la nube');
      expect(servicio.datos['u1']!.$2, contains('g1'), reason: 'la nube no se pisó');
      expect(
        jsonDecode(File('$carpeta${sep}finanzas.json').readAsStringSync()),
        isA<Map<String, dynamic>>(),
        reason: 'el archivo quedó bien otra vez',
      );
      final apartados = Directory(carpeta)
          .listSync()
          .where((f) => f.path.contains('finanzas-danado-'))
          .length;
      expect(apartados, contenido.isEmpty ? 0 : 1, reason: 'lo dañado se aparta, no se borra');
    });
  }

  test('primera cuenta adopta los datos que ya había sin cuenta y los sube', () async {
    final servicio = NubeFalsa();
    final c1 = pc('pc1');
    // Datos usados antes sin cuenta.
    final (sinCuenta, nubeLocal) = await computadora(c1, servicio);
    await nubeLocal.usarSinCuenta();
    await sinCuenta.guardarMovimiento(gasto('viejo', 1000));

    final (store, nube) = await computadora(c1, servicio);
    expect(await nube.registrarse('ana@x.com', 'secreta', nombre: 'Ana'), isTrue);
    expect(nube.estado, EstadoNube.lista);
    expect(store.todos.map((m) => m.id), ['viejo'], reason: 'adoptó los datos sin cuenta');
    expect(store.nombreUsuario, 'Ana');
    expect(servicio.datos['u1']!.$2, contains('viejo'), reason: 'se subieron');

    // Una segunda cuenta en la misma PC empieza vacía (los datos ya se adoptaron).
    final (store2, nube2) = await computadora(c1, servicio);
    await nube2.registrarse('beto@x.com', 'secreta');
    expect(store2.todos, isEmpty);
  });

  test('otra computadora baja los datos; los cambios se suben solos', () async {
    final servicio = NubeFalsa();
    final (s1, n1) = await computadora(pc('pc1'), servicio);
    await n1.registrarse('ana@x.com', 'secreta');
    await s1.guardarMovimiento(gasto('a', 1000));
    await esperarSubida();
    expect(servicio.datos['u1']!.$2, contains('"a"'));

    final (s2, n2) = await computadora(pc('pc2'), servicio);
    expect(await n2.iniciarSesion('ana@x.com', 'mala'), isFalse);
    expect(n2.error, 'Correo o contraseña incorrectos.');
    expect(await n2.iniciarSesion('ana@x.com', 'secreta'), isTrue);
    expect(s2.todos.map((m) => m.id), ['a']);

    await s2.guardarMovimiento(gasto('b', 2000));
    await esperarSubida();
    await n2.cerrarSesion();
    expect(n2.estado, EstadoNube.sinSesion);
    expect(s2.cargando, isTrue, reason: 'los datos salen de la memoria');

    // La PC1 se vuelve a abrir: trae lo nuevo.
    final (s1b, n1b) = await computadora(pc('pc1'), servicio);
    await n1b.iniciarSesion('ana@x.com', 'secreta');
    expect(s1b.todos.map((m) => m.id).toSet(), {'a', 'b'});
  });

  test('conflicto: cambios en dos computadoras a la vez no se pisan', () async {
    final servicio = NubeFalsa();
    final (s1, n1) = await computadora(pc('pc1'), servicio);
    await n1.registrarse('ana@x.com', 'secreta');
    final (s2, n2) = await computadora(pc('pc2'), servicio);
    await n2.iniciarSesion('ana@x.com', 'secreta');

    await s2.guardarMovimiento(gasto('desde-pc2', 2000));
    await esperarSubida();
    await s1.guardarMovimiento(gasto('desde-pc1', 1000));
    await esperarSubida();
    expect(n1.conflicto, isTrue);
    expect(servicio.datos['u1']!.$2, contains('desde-pc2'), reason: 'no se pisó');

    // Quedarse con lo de la nube: lo de acá queda respaldado en un archivo.
    await n1.usarLosDeLaNube();
    expect(n1.conflicto, isFalse);
    expect(s1.todos.map((m) => m.id), ['desde-pc2']);
    final respaldos = Directory(s1.rutaDatos!)
        .listSync()
        .where((f) => f.path.contains('antes-de-sincronizar'));
    expect(respaldos, hasLength(1));
  });

  test('al volver a entrar con cambios sin subir, NO se reemplazan por los de la nube', () async {
    final servicio = NubeFalsa();
    final c1 = pc('pc1');
    final (s1, n1) = await computadora(c1, servicio);
    await n1.registrarse('ana@x.com', 'secreta');
    // Otra computadora sube una versión vieja/distinta.
    final (s2, n2) = await computadora(pc('pc2'), servicio);
    await n2.iniciarSesion('ana@x.com', 'secreta');
    await s2.guardarMovimiento(gasto('de-la-otra', 1));
    await esperarSubida();
    // En esta computadora se hacen cambios (no se pueden subir: conflicto).
    await s1.guardarMovimiento(gasto('mis-datos', 2));
    await esperarSubida();
    expect(n1.conflicto, isTrue);
    await n1.cerrarSesion();

    // Se vuelve a entrar: los datos de acá siguen, y se pregunta con cuáles quedarse.
    final (s1b, n1b) = await computadora(c1, servicio);
    await n1b.iniciar();
    await n1b.iniciarSesion('ana@x.com', 'secreta');
    expect(s1b.todos.map((m) => m.id), ['mis-datos'], reason: 'no se pierden');
    expect(n1b.conflicto, isTrue);
    expect(n1b.aviso, contains('otra versión'));
    await n1b.usarLosDeAca();
    expect(servicio.datos['u1']!.$2, contains('mis-datos'));
  });

  test('conflicto: quedarse con lo de esta computadora', () async {
    final servicio = NubeFalsa();
    final (s1, n1) = await computadora(pc('pc1'), servicio);
    await n1.registrarse('ana@x.com', 'secreta');
    final (s2, n2) = await computadora(pc('pc2'), servicio);
    await n2.iniciarSesion('ana@x.com', 'secreta');
    await s2.guardarMovimiento(gasto('desde-pc2', 2000));
    await esperarSubida();
    await s1.guardarMovimiento(gasto('desde-pc1', 1000));
    await esperarSubida();
    await n1.usarLosDeAca();
    expect(n1.conflicto, isFalse);
    expect(servicio.datos['u1']!.$2, contains('desde-pc1'));
  });

  test('sin reglas publicadas o sin internet se sigue usando la app con aviso', () async {
    final servicio = NubeFalsa();
    final (s0, n0) = await computadora(pc('pc0'), servicio);
    await n0.registrarse('ana@x.com', 'secreta');
    await s0.guardarMovimiento(gasto('x0', 1));
    await esperarSubida();

    servicio.sinPermiso = true;
    final (s1, n1) = await computadora(pc('pc1'), servicio);
    await n1.iniciarSesion('ana@x.com', 'secreta');
    expect(n1.estado, EstadoNube.lista);
    expect(n1.sinReglas, isTrue);
    expect(n1.aviso, isNotNull);

    // Se arreglan las reglas: "Reintentar" trae los datos.
    servicio.sinPermiso = false;
    await n1.sincronizarAhora();
    expect(n1.sinReglas, isFalse);
    expect(n1.aviso, isNull);
    expect(s1.todos.map((m) => m.id), ['x0'], reason: 'sin cambios acá: trae lo de la nube');

    // Con cambios en los dos lados, pregunta con cuáles quedarse.
    servicio.sinPermiso = true;
    final (s2, n2) = await computadora(pc('pc2'), servicio);
    await n2.iniciarSesion('ana@x.com', 'secreta');
    await s2.guardarMovimiento(gasto('y', 2));
    servicio.sinPermiso = false;
    await n2.sincronizarAhora();
    expect(n2.conflicto, isTrue);
  });

  test(
    'al abrir siempre pide iniciar sesión, con los datos recordados (cifrados) ya escritos',
    () async {
      final servicio = NubeFalsa();
      final c1 = pc('pc1');
      final (s1, n1) = await computadora(c1, servicio);
      await n1.registrarse('ana@x.com', 'secreta', recordar: true);
      await s1.guardarMovimiento(gasto('a', 1000));
      await esperarSubida();
      final sesion = File('${c1.path}${Platform.pathSeparator}sesion.dat');
      expect(sesion.existsSync(), isTrue);
      final crudo = sesion.readAsStringSync(encoding: const SystemEncoding());
      expect(crudo, isNot(contains('secreta')), reason: 'la contraseña no queda en texto plano');
      expect(crudo, isNot(contains('r-u1')));

      // Al abrir de nuevo: pantalla de bloqueo, no entra sola.
      final (s2, n2) = await computadora(c1, servicio);
      await n2.iniciar();
      expect(n2.estado, EstadoNube.sinSesion);
      expect(n2.correoRecordado, 'ana@x.com');
      expect(n2.claveRecordada, 'secreta');
      await n2.iniciarSesion('ana@x.com', 'secreta');
      expect(n2.estado, EstadoNube.lista);
      expect(s2.todos.map((m) => m.id), ['a']);

      // Cerrar sesión sigue recordando (la próxima vez aparecen escritos).
      await n2.cerrarSesion();
      expect(sesion.existsSync(), isTrue);

      // Sin internet: con los datos recordados se entra con lo de esta computadora.
      servicio.sinInternet = true;
      final (s3, n3) = await computadora(c1, servicio);
      await n3.iniciar();
      expect(n3.estado, EstadoNube.sinSesion);
      expect(
        await n3.iniciarSesion('ana@x.com', 'otra'),
        isFalse,
        reason: 'tiene que ser la misma',
      );
      expect(await n3.iniciarSesion('ana@x.com', 'secreta'), isTrue);
      expect(n3.aviso, contains('Sin conexión'));
      expect(s3.todos.map((m) => m.id), ['a']);

      // Sin "Recordar", se olvida.
      servicio.sinInternet = false;
      final (_, n4) = await computadora(c1, servicio);
      await n4.iniciar();
      await n4.iniciarSesion('ana@x.com', 'secreta', recordar: false);
      expect(sesion.existsSync(), isFalse);
    },
  );

  test('las fotos de compras se sincronizan entre computadoras', () async {
    final servicio = NubeFalsa();
    final (s1, n1) = await computadora(pc('pc1'), servicio);
    await n1.registrarse('ana@x.com', 'secreta');
    final foto = await s1.guardarImagen(Uint8List.fromList([1, 2, 3, 4]), 'png');
    await s1.guardarCompra(Compra(id: 'c', nombre: 'Tele', precio: 100, imagen: foto));
    await esperarSubida();
    expect(servicio.fotos['u1/$foto'], [1, 2, 3, 4]);

    final (s2, n2) = await computadora(pc('pc2'), servicio);
    await n2.iniciarSesion('ana@x.com', 'secreta');
    expect(s2.archivoImagen(foto).readAsBytesSync(), [1, 2, 3, 4], reason: 'la bajó');

    // Quitar la foto en la PC2 la borra de la nube.
    await s2.guardarCompra(s2.compras.single.copiar(quitarImagen: true));
    await esperarSubida();
    expect(servicio.fotos, isEmpty);
  });

  for (final ancho in [1400.0, 400.0]) {
    testWidgets('inicio de sesión, crear cuenta y panel con la cuenta (${ancho.toInt()}px)', (
      tester,
    ) async {
      tester.view.physicalSize = Size(ancho, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final servicio = NubeFalsa();
      final (store, nube) =
          await tester.runAsync(() => computadora(pc('pc'), servicio)) ??
          (throw StateError('sin computadora'));
      await tester.runAsync(nube.iniciar);
      await tester.pumpWidget(FinanzasApp(store: store, nube: nube));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar sesión'), findsWidgets);

      expect(find.text('Bienvenido'), findsOneWidget);
      await tester.tap(find.text('Regístrate'));
      await tester.pumpAndSettle();
      expect(find.text('Confirmar contraseña'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Crear cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Crear cuenta'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe tu correo'), findsOneWidget, reason: 'valida antes de enviar');
      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();
      expect(find.text('Restablecer contraseña'), findsOneWidget);

      await tester.runAsync(() => nube.registrarse('ana@x.com', 'secreta', nombre: 'Ana'));
      await tester.pumpAndSettle();
      expect(nube.estado, EstadoNube.lista);
      if (ancho >= 720) {
        expect(find.text('Ana'), findsOneWidget, reason: 'tarjeta de perfil (solo el nombre)');
      }
      nube.aviso = 'Sin conexión a internet.';
      nube.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      nube.dispose();
    });
  }
}
