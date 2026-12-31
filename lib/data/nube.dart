import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../util/disco.dart';
import '../util/firebase_rest.dart';
import '../util/navegador.dart';
import '../util/proteger.dart';
import 'finanzas_store.dart';

enum EstadoNube {
  /// Revisando si hay una sesión recordada.
  iniciando,

  /// Pantalla de inicio de sesión.
  sinSesion,

  /// Entrando y trayendo los datos.
  abriendo,

  /// Adentro de la app (con cuenta o sin cuenta).
  lista,
}

/// Cuenta en la nube y sincronización de los datos entre computadoras.
///
/// Cada cuenta tiene sus datos en su propia carpeta (`usuarios/<uid>`). Al entrar se comparan
/// con la nube: si la nube tiene algo más nuevo se baja (guardando antes un respaldo de lo
/// local si tenía cambios sin subir); si no, se sube lo local. Mientras se usa la app, cada
/// cambio se sube unos segundos después. No es para usar la misma cuenta en dos
/// computadoras al mismo tiempo: si pasa, se avisa del conflicto en vez de pisar datos.
class Nube extends ChangeNotifier {
  Nube({required this.store, ServicioNube? servicio, this.espera = const Duration(seconds: 8)})
    : servicio = servicio ?? FirebaseNube();

  final FinanzasStore store;
  final ServicioNube servicio;

  /// Cuánto esperar después de un cambio antes de subirlo (para juntar varios).
  final Duration espera;

  EstadoNube estado = EstadoNube.iniciando;
  SesionNube? _sesion;
  bool _recordar = true;

  /// Error de la pantalla de inicio de sesión.
  String? error;

  /// Aviso de la sincronización (sin internet, reglas sin publicar...). No bloquea la app.
  String? aviso;

  /// Faltan las reglas de Firestore para Wallet.
  bool sinReglas = false;

  /// Otra computadora subió datos más nuevos mientras esta tenía cambios.
  bool conflicto = false;

  /// Cuándo se guardó la versión que hay en la nube (para el aviso de conflicto).
  DateTime? fechaNube;

  String get _avisoConflicto {
    final f = fechaNube;
    final cuando = f == null
        ? ''
        : ' (guardada el ${f.day}/${f.month}/${f.year} a las '
              '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')})';
    return 'En la nube hay otra versión de tus datos$cuando, distinta de la de esta computadora.';
  }

  bool sincronizando = false;
  DateTime? ultimaSincronizacion;

  Timer? _temporizador;
  Timer? _periodico;
  bool _pendiente = false;
  _EstadoLocal _local = const _EstadoLocal(null, null, {});

  bool get conCuenta => _sesion != null;
  String? get correo => _sesion?.correo;

  Disco get _disco => store.disco;

  static const _archivoSesion = 'sesion.dat';

  /// En la web solo se recuerda el correo (no hay cifrado para guardar la contraseña).
  static const _correoWeb = 'sesion-correo';

  String _carpetaUsuario(String uid) => unir(['usuarios', uid]);

  // ───────────────────────── Entrar y salir ─────────────────────────

  /// Al abrir la app: si hay una sesión recordada entra solo; si no, pide iniciar sesión.
  /// Correo y contraseña guardados con "Recordar" (para dejarlos escritos en la pantalla de
  /// inicio de sesión, como en Finance).
  String? correoRecordado;
  String? claveRecordada;
  String? _uidRecordado;
  String? _refreshRecordado;
  String _claveActual = '';

  /// Al abrir la app: siempre la pantalla de bloqueo (con los datos recordados ya escritos).
  Future<void> iniciar() async {
    if (kIsWeb) {
      correoRecordado = await _disco.leer(_correoWeb);
      await _leerLlave();
      correoRecordado ??= _llave?.correo;
      faceIdDisponible = await llaveDisponible();
    }
    final g = await _leerSesion();
    if (g != null) {
      _uidRecordado = g.uid;
      correoRecordado = g.correo;
      _refreshRecordado = g.refreshToken;
      claveRecordada = g.clave;
    }
    estado = EstadoNube.sinSesion;
    notifyListeners();
  }

  Future<bool> iniciarSesion(String correo, String clave, {bool recordar = true}) => _entrarCon(
    () => servicio.entrar(correo, clave),
    recordar: recordar,
    correo: correo,
    clave: clave,
  );

  Future<bool> registrarse(
    String correo,
    String clave, {
    String nombre = '',
    bool recordar = true,
  }) => _entrarCon(
    () => servicio.registrar(correo, clave),
    recordar: recordar,
    nombreNuevo: nombre,
    correo: correo,
    clave: clave,
  );

  Future<bool> _entrarCon(
    Future<SesionNube> Function() pedir, {
    required bool recordar,
    required String correo,
    required String clave,
    String nombreNuevo = '',
  }) async {
    error = null;
    estado = EstadoNube.abriendo;
    notifyListeners();
    try {
      _sesion = await pedir();
    } on ErrorNube catch (e) {
      // Sin internet: si son los mismos datos recordados, se entra con lo de esta computadora
      // y se sincroniza cuando vuelva la conexión.
      final recordados =
          correo.trim().toLowerCase() == correoRecordado?.toLowerCase() &&
          clave == claveRecordada &&
          _uidRecordado != null &&
          _refreshRecordado != null;
      if (!(e.sinConexion && recordados)) {
        error = e.mensaje;
        estado = EstadoNube.sinSesion;
        notifyListeners();
        return false;
      }
      _sesion = SesionNube(
        uid: _uidRecordado!,
        correo: correoRecordado!,
        idToken: '',
        refreshToken: _refreshRecordado!,
        expira: DateTime(2000),
      );
    }
    _claveActual = clave;
    _recordar = recordar;
    if (recordar) {
      await _guardarSesion();
    } else {
      await _borrarSesion();
      correoRecordado = null;
      claveRecordada = null;
      _uidRecordado = null;
      _refreshRecordado = null;
    }
    await _abrir(nombreNuevo: nombreNuevo);
    return true;
  }

  Future<String?> recuperarClave(String correo) async {
    try {
      await servicio.recuperarClave(correo);
      return null;
    } on ErrorNube catch (e) {
      return e.mensaje;
    }
  }

  /// Usar la app sin cuenta: los datos quedan solo en esta computadora.
  Future<void> usarSinCuenta() async {
    error = null;
    _sesion = null;
    await store.cargar();
    estado = EstadoNube.lista;
    notifyListeners();
  }

  /// Sube lo pendiente, olvida la sesión y vuelve a la pantalla de inicio de sesión.
  Future<void> cerrarSesion() async {
    _temporizador?.cancel();
    _periodico?.cancel();
    if (conCuenta) await _subir();
    final s = _sesion;
    if (s != null && _recordar) {
      _uidRecordado = s.uid;
      correoRecordado = s.correo;
      _refreshRecordado = s.refreshToken;
      claveRecordada = _claveActual;
    }
    _sesion = null;
    aviso = null;
    conflicto = false;
    sinReglas = false;
    ultimaSincronizacion = null;
    store.cerrarDatos();
    estado = EstadoNube.sinSesion;
    notifyListeners();
  }

  /// Al cerrar la ventana: subir lo que falte.
  Future<void> alCerrarApp() async {
    _temporizador?.cancel();
    if (conCuenta && _pendiente) await _subir();
  }

  // ───────────────────────── Abrir la cuenta ─────────────────────────

  Future<void> _abrir({String nombreNuevo = ''}) async {
    final s = _sesion!;
    estado = EstadoNube.abriendo;
    notifyListeners();
    final carpeta = _carpetaUsuario(s.uid);
    try {
      await _abrirCuenta(s, carpeta, nombreNuevo);
    } catch (e) {
      // Nunca quedarse en "Trayendo tus datos..." para siempre.
      store.alGuardar = null;
      store.cerrarDatos();
      _sesion = null;
      error = 'No se pudieron abrir tus datos ($e). Probá de nuevo.';
      estado = EstadoNube.sinSesion;
      notifyListeners();
    }
  }

  Future<void> _abrirCuenta(SesionNube s, String carpeta, String nombreNuevo) async {
    await store.cargar(carpeta: carpeta);
    // Si el archivo estaba vacío o dañado, es como si no hubiera datos acá: se bajan de la nube.
    final existia = !store.archivoDanado && await _disco.existe(unir([carpeta, 'finanzas.json']));
    _local = await _EstadoLocal.leer(_disco, carpeta);
    // Carpeta nueva: lo que hay ahora (vacío) cuenta como "sin cambios propios".
    if (!existia) _local = _EstadoLocal(null, huella(store.datosTexto), const {});
    try {
      await _asegurarToken();
      final meta = await servicio.leerMeta(_sesion!);
      if (meta == null) {
        // Primera vez de esta cuenta: se sube lo de esta computadora (los datos que ya
        // tenías sin cuenta pasan a ser de la primera cuenta que entra).
        if (!existia && await _adoptarDatosSinCuenta(s.uid)) {
          await store.cargar(carpeta: carpeta);
        }
        if (nombreNuevo.trim().isNotEmpty && store.nombreUsuario.isEmpty) {
          await store.setNombreUsuario(nombreNuevo);
        }
        await _subir(tokenEsperado: null, usarLocal: false);
      } else if (meta.token == _local.token) {
        if (huella(store.datosTexto) != _local.huella) await _subir();
        ultimaSincronizacion = meta.actualizado;
      } else if (existia && huella(store.datosTexto) != _local.huella) {
        // Hay cambios acá sin subir Y otra versión en la nube: nunca reemplazar los datos de
        // esta computadora sin preguntar. Se queda con los de acá hasta que la persona elija.
        conflicto = true;
        fechaNube = meta.actualizado;
        aviso = _avisoConflicto;
      } else {
        await _bajar(meta, respaldarSiHayCambios: existia);
      }
      if (!conflicto) await _sincronizarFotos();
      if (!conflicto) aviso = null;
      sinReglas = false;
    } on ErrorNube catch (e) {
      aviso = e.mensaje;
      sinReglas = e.sinPermiso;
    }
    store.alGuardar = _programarSubida;
    _periodico?.cancel();
    // Cada 5 minutos: reintentar si hubo un problema (ej. sin internet) o subir lo pendiente.
    _periodico = Timer.periodic(const Duration(minutes: 5), (_) {
      if (aviso != null && !conflicto) {
        sincronizarAhora();
      } else if (_pendiente) {
        _subir();
      }
    });
    estado = EstadoNube.lista;
    notifyListeners();
  }

  /// Copia los datos de "sin cuenta" (y sus fotos) a la carpeta de la cuenta, una sola vez.
  Future<bool> _adoptarDatosSinCuenta(String uid) async {
    const marca = 'datos-adoptados.txt';
    final raiz = await _disco.leer('finanzas.json');
    if (await _disco.existe(marca) || raiz == null) return false;
    final destino = _carpetaUsuario(uid);
    await _disco.escribir(unir([destino, 'finanzas.json']), raiz);
    for (final n in await _disco.listar('imagenes')) {
      final bytes = await _disco.leerBytes(unir(['imagenes', n]));
      if (bytes != null) await _disco.escribirBytes(unir([destino, 'imagenes', n]), bytes);
    }
    await _disco.escribir(marca, uid);
    return true;
  }

  // ───────────────────────── Sincronizar ─────────────────────────

  void _programarSubida() {
    if (!conCuenta) return;
    _pendiente = true;
    _temporizador?.cancel();
    _temporizador = Timer(espera, _subir);
  }

  Future<void> _asegurarToken() async {
    final s = _sesion!;
    if (!s.porVencer) return;
    _sesion = await servicio.refrescar(s.refreshToken, s.correo);
    if (_recordar) await _guardarSesion();
  }

  /// Sube los datos si cambiaron desde la última sincronización.
  Future<void> _subir({String? tokenEsperado, bool usarLocal = true, bool forzar = false}) async {
    if (_sesion == null) return;
    if (sincronizando) {
      _pendiente = true;
      return;
    }
    final texto = store.datosTexto;
    final h = huella(texto);
    if (!forzar && usarLocal && h == _local.huella && _local.token != null) {
      _pendiente = false;
      return;
    }
    sincronizando = true;
    _pendiente = false;
    notifyListeners();
    try {
      await _asegurarToken();
      final meta = await servicio.subir(
        _sesion!,
        texto,
        tokenEsperado: usarLocal ? _local.token : tokenEsperado,
        forzar: forzar,
      );
      _local = _EstadoLocal(meta.token, h, _local.fotos);
      await _local.guardar(_disco, _carpetaUsuario(_sesion!.uid));
      await _sincronizarFotos();
      ultimaSincronizacion = meta.actualizado ?? DateTime.now();
      aviso = null;
      sinReglas = false;
      conflicto = false;
    } on ConflictoNube {
      conflicto = true;
      aviso = _avisoConflicto;
    } on ErrorNube catch (e) {
      aviso = e.mensaje;
      sinReglas = e.sinPermiso;
      _pendiente = true;
    } finally {
      sincronizando = false;
      notifyListeners();
    }
    if (_pendiente && !conflicto && aviso == null) _programarSubida();
  }

  Future<void> _bajar(MetaNube meta, {required bool respaldarSiHayCambios}) async {
    final carpeta = _carpetaUsuario(_sesion!.uid);
    if (respaldarSiHayCambios && huella(store.datosTexto) != _local.huella) {
      final ahora = DateTime.now();
      final nombre =
          'finanzas-antes-de-sincronizar-${ahora.year}-${ahora.month.toString().padLeft(2, '0')}-'
          '${ahora.day.toString().padLeft(2, '0')}-${ahora.hour}${ahora.minute.toString().padLeft(2, '0')}.json';
      await _disco.escribir(unir([carpeta, nombre]), store.datosTexto);
    }
    final texto = await servicio.bajar(_sesion!, meta);
    store.alGuardar = null;
    await store.reemplazarDatos(texto);
    _local = _EstadoLocal(meta.token, huella(store.datosTexto), _local.fotos);
    await _local.guardar(_disco, carpeta);
    await _sincronizarFotos();
    ultimaSincronizacion = meta.actualizado ?? DateTime.now();
    conflicto = false;
  }

  /// Fotos de compras e inventario: sube las nuevas, baja las que faltan en esta
  /// computadora y borra de la nube las que ya no se usan. Si algo falla, se reintenta en la
  /// próxima sincronización.
  Future<void> _sincronizarFotos() async {
    final s = _sesion;
    if (s == null) return;
    final enNube = {..._local.fotos};
    final enUso = store.fotosEnUso;
    var bajoAlguna = false;
    try {
      for (final n in enUso) {
        final existe = await store.existeImagen(n);
        if (existe && !enNube.contains(n)) {
          final local = await store.leerImagen(n);
          if (local != null) await servicio.subirFoto(s, n, local);
          enNube.add(n);
        } else if (!existe) {
          final bytes = await servicio.bajarFoto(s, n);
          if (bytes != null) {
            await store.escribirImagen(n, bytes);
            enNube.add(n);
            bajoAlguna = true;
          }
        }
      }
      for (final n in enNube.difference(enUso).toList()) {
        await servicio.borrarFoto(s, n);
        enNube.remove(n);
      }
    } on ErrorNube {
      // Queda para la próxima.
    } finally {
      _local = _EstadoLocal(_local.token, _local.huella, enNube);
      await _local.guardar(_disco, _carpetaUsuario(s.uid));
      if (bajoAlguna) store.avisarCambio();
    }
  }

  /// Botón "Sincronizar ahora": trae lo nuevo de la nube o sube lo de acá.
  Future<void> sincronizarAhora() async {
    if (_sesion == null || sincronizando) return;
    sincronizando = true;
    notifyListeners();
    try {
      await _asegurarToken();
      final meta = await servicio.leerMeta(_sesion!);
      sincronizando = false;
      sinReglas = false;
      if (meta != null && meta.token != _local.token) {
        if (huella(store.datosTexto) != _local.huella) {
          // Cambios en los dos lados: que la persona elija.
          conflicto = true;
          aviso = _avisoConflicto;
        } else {
          await _bajar(meta, respaldarSiHayCambios: false);
          store.alGuardar = _programarSubida;
          aviso = null;
        }
      } else {
        await _subir(tokenEsperado: meta?.token, usarLocal: meta != null);
      }
    } on ErrorNube catch (e) {
      aviso = e.mensaje;
      sinReglas = e.sinPermiso;
    } finally {
      sincronizando = false;
      notifyListeners();
    }
  }

  /// Conflicto: quedarse con lo de la nube (lo de acá se guarda de respaldo).
  Future<void> usarLosDeLaNube() async {
    try {
      await _asegurarToken();
      final meta = await servicio.leerMeta(_sesion!);
      if (meta != null) await _bajar(meta, respaldarSiHayCambios: true);
      store.alGuardar = _programarSubida;
      aviso = null;
    } on ErrorNube catch (e) {
      aviso = e.mensaje;
    }
    notifyListeners();
  }

  /// Conflicto: quedarse con lo de esta computadora (reemplaza lo de la nube).
  Future<void> usarLosDeAca() => _subir(forzar: true);

  // ───────────────────────── Face ID (versión web) ─────────────────────────

  static const _archivoLlave = 'llave-faceid';

  /// El teléfono tiene Face ID / Touch ID para la web.
  bool faceIdDisponible = false;

  _LlaveGuardada? _llave;

  /// Hay una llave de Face ID guardada para entrar sin contraseña.
  bool get conFaceId => _llave != null && _llave!.sesion.isNotEmpty;

  /// Se creó la llave pero falta un segundo Face ID para cifrar la sesión.
  bool get faceIdPorConfirmar => _llave != null && _llave!.sesion.isEmpty;

  /// Correo de la llave de Face ID.
  String? get correoFaceId => _llave?.correo;

  Future<void> _leerLlave() async {
    try {
      final t = await _disco.leer(_archivoLlave);
      _llave = t == null ? null : _LlaveGuardada.desdeJson(jsonDecode(t) as Map<String, dynamic>);
    } catch (_) {
      _llave = null;
    }
  }

  Future<void> _guardarLlave() async {
    final l = _llave;
    if (l == null) {
      await _disco.borrar(_archivoLlave);
    } else {
      await _disco.escribir(_archivoLlave, jsonEncode(l.aJson()));
    }
    notifyListeners();
  }

  String get _datosSesion =>
      jsonEncode({'uid': _sesion!.uid, 'refreshToken': _sesion!.refreshToken});

  /// Paso 1: crea la llave (pide Face ID). Hay que llamarla directo desde el toque del botón.
  /// Si el teléfono da la clave para cifrar, queda lista; si no, falta [confirmarFaceId].
  Future<String?> activarFaceId() async {
    final s = _sesion;
    if (s == null) return 'Primero iniciá sesión.';
    final pedido = crearLlave(s.correo);
    try {
      final r = await pedido;
      if (!r.prf) {
        // Sin cifrado del teléfono: la sesión queda guardada detrás del Face ID.
        _llave = _LlaveGuardada(correo: s.correo, id: r.id, prf: false, sesion: _datosSesion);
      } else if (r.secreto.isNotEmpty) {
        final cifrada = await cifrarConLlave(r.secreto, _datosSesion);
        _llave = _LlaveGuardada(correo: s.correo, id: r.id, prf: true, sesion: cifrada);
      } else {
        _llave = _LlaveGuardada(correo: s.correo, id: r.id, prf: true, sesion: '');
      }
      await _guardarLlave();
      return null;
    } catch (_) {
      return 'No se pudo activar Face ID.';
    }
  }

  /// Paso 2 (solo si hace falta): un segundo Face ID da la clave para cifrar la sesión.
  Future<String?> confirmarFaceId() async {
    final l = _llave;
    if (l == null || _sesion == null) return 'Primero activá Face ID.';
    final pedido = usarLlave(l.id);
    try {
      final secreto = await pedido;
      if (secreto.isEmpty) return 'Este teléfono no permitió cifrar la sesión.';
      _llave = l.conSesion(await cifrarConLlave(secreto, _datosSesion));
      await _guardarLlave();
      return null;
    } catch (_) {
      return 'No se pudo confirmar Face ID.';
    }
  }

  Future<void> desactivarFaceId() async {
    _llave = null;
    await _guardarLlave();
  }

  /// Entrar con Face ID (sin escribir la contraseña). Llamarla directo desde el toque.
  Future<bool> entrarConFaceId() async {
    final l = _llave;
    if (l == null || l.sesion.isEmpty) return false;
    final pedido = usarLlave(l.id);
    String datos;
    try {
      final secreto = await pedido;
      if (l.prf) {
        if (secreto.isEmpty) throw StateError('sin clave');
        datos = await descifrarConLlave(secreto, l.sesion);
      } else {
        datos = l.sesion;
      }
    } catch (_) {
      error = 'No se pudo entrar con Face ID. Entrá con tu contraseña.';
      notifyListeners();
      return false;
    }
    final j = jsonDecode(datos) as Map<String, dynamic>;
    final ok = await _entrarCon(
      () => servicio.refrescar(j['refreshToken'] as String, l.correo),
      recordar: true,
      correo: l.correo,
      clave: '',
    );
    if (!ok) {
      // La sesión guardada ya no sirve (ej. cambió la contraseña): hay que volver a activarlo.
      error = 'Tu sesión de Face ID venció. Entrá con tu contraseña y activalo de nuevo.';
      _llave = null;
      await _guardarLlave();
    }
    return ok;
  }

  // ───────────────────────── Sesión recordada ─────────────────────────

  Future<void> _guardarSesion() async {
    final s = _sesion;
    if (s == null) return;
    final datos = utf8.encode(
      jsonEncode({
        'uid': s.uid,
        'correo': s.correo,
        'refreshToken': s.refreshToken,
        'clave': _claveActual,
      }),
    );
    if (kIsWeb) return _disco.escribir(_correoWeb, s.correo);
    final cifrado = protegerDatos(Uint8List.fromList(datos));
    if (cifrado == null) return; // Sin cifrado no se recuerda (no se guarda el token en claro).
    await _disco.escribirBytes(_archivoSesion, cifrado);
  }

  Future<({String uid, String correo, String refreshToken, String clave})?> _leerSesion() async {
    try {
      final guardado = await _disco.leerBytes(_archivoSesion);
      if (guardado == null) return null;
      final datos = desprotegerDatos(guardado);
      if (datos == null) return null;
      final j = jsonDecode(utf8.decode(datos)) as Map<String, dynamic>;
      return (
        uid: j['uid'] as String,
        correo: j['correo'] as String,
        refreshToken: j['refreshToken'] as String,
        clave: (j['clave'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _borrarSesion() async {
    await _disco.borrar(_archivoSesion);
    await _disco.borrar(_correoWeb);
  }

  @override
  void dispose() {
    _cerrada = true;
    _temporizador?.cancel();
    _periodico?.cancel();
    super.dispose();
  }

  // Una subida puede terminar después de cerrarse (al salir de la app o en las pruebas).
  bool _cerrada = false;

  @override
  void notifyListeners() {
    if (!_cerrada) super.notifyListeners();
  }
}

/// Lo último que esta computadora sabe de la nube: el token de la versión y la huella de los
/// datos que se subieron o bajaron (para saber si después hubo cambios acá).
class _EstadoLocal {
  const _EstadoLocal(this.token, this.huella, this.fotos);

  final String? token;
  final String? huella;

  /// Fotos (compras e inventario) que ya están en la nube.
  final Set<String> fotos;

  static String _archivo(String carpeta) => unir([carpeta, 'nube.json']);

  static Future<_EstadoLocal> leer(Disco disco, String carpeta) async {
    try {
      final j = jsonDecode((await disco.leer(_archivo(carpeta)))!) as Map<String, dynamic>;
      return _EstadoLocal(j['token'] as String?, j['huella'] as String?, {
        ...((j['fotos'] as List<dynamic>?) ?? const []).cast<String>(),
      });
    } catch (_) {
      return const _EstadoLocal(null, null, {});
    }
  }

  Future<void> guardar(Disco disco, String carpeta) => disco.escribir(
    _archivo(carpeta),
    jsonEncode({'token': token, 'huella': huella, 'fotos': fotos.toList()}),
  );
}

/// Llave de Face ID guardada en el navegador: su id y la sesión (cifrada con la clave que da
/// el Face ID si el teléfono lo permite).
class _LlaveGuardada {
  const _LlaveGuardada({
    required this.correo,
    required this.id,
    required this.prf,
    required this.sesion,
  });

  factory _LlaveGuardada.desdeJson(Map<String, dynamic> j) => _LlaveGuardada(
    correo: j['correo'] as String,
    id: j['id'] as String,
    prf: j['prf'] == true,
    sesion: (j['sesion'] as String?) ?? '',
  );

  final String correo;
  final String id;
  final bool prf;
  final String sesion;

  _LlaveGuardada conSesion(String s) => _LlaveGuardada(correo: correo, id: id, prf: prf, sesion: s);

  Map<String, dynamic> aJson() => {'correo': correo, 'id': id, 'prf': prf, 'sesion': sesion};
}
