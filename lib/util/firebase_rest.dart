import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;

/// Cuentas en la nube con Firebase (el mismo proyecto que usa Finance en Electron, así que
/// sirve la misma cuenta), usando sus servicios REST: Authentication para entrar y
/// Firestore para guardar los datos.
///
/// Los datos de Wallet van en `walletSync/{uid}` (aparte de los de Finance), comprimidos y
/// partidos en trozos (`walletSync/{uid}/chunks/{n}`) por el límite de 1 MiB por documento.
///
/// La configuración es pública a propósito (Firebase la diseñó para ir dentro de la app); lo
/// que protege los datos son las reglas de seguridad del proyecto.
const _apiKey = 'AIzaSyAiIvPgrBqMeEmooab0ATIDf19N_kFesJw';
const _proyecto = 'finance-app-f4d5a';
const _coleccion = 'walletSync';

class SesionNube {
  const SesionNube({
    required this.uid,
    required this.correo,
    required this.idToken,
    required this.refreshToken,
    required this.expira,
  });

  final String uid;
  final String correo;
  final String idToken;
  final String refreshToken;
  final DateTime expira;

  bool get porVencer => DateTime.now().isAfter(expira.subtract(const Duration(minutes: 2)));
}

class ErrorNube implements Exception {
  const ErrorNube(this.mensaje, {this.sinPermiso = false, this.sinConexion = false});

  final String mensaje;

  /// Las reglas de Firestore no dejan leer/escribir `walletSync` (hay que publicarlas).
  final bool sinPermiso;
  final bool sinConexion;

  @override
  String toString() => mensaje;
}

/// Otra computadora subió datos más nuevos desde la última vez que esta sincronizó.
class ConflictoNube implements Exception {
  const ConflictoNube();
}

/// Datos de la última subida.
class MetaNube {
  const MetaNube({required this.token, required this.trozos, this.actualizado});

  final String token;
  final int trozos;
  final DateTime? actualizado;
}

/// Lo que Wallet necesita de la nube (así las pruebas usan una nube falsa).
abstract class ServicioNube {
  Future<SesionNube> entrar(String correo, String clave);
  Future<SesionNube> registrar(String correo, String clave);
  Future<SesionNube> refrescar(String refreshToken, String correo);
  Future<void> recuperarClave(String correo);
  Future<MetaNube?> leerMeta(SesionNube s);

  /// Baja el texto (JSON) de los datos.
  Future<String> bajar(SesionNube s, MetaNube meta);

  /// Sube los datos si en la nube sigue [tokenEsperado] (o lanza [ConflictoNube]); con
  /// [forzar] los sube igual. Devuelve el nuevo token.
  Future<MetaNube> subir(
    SesionNube s,
    String texto, {
    required String? tokenEsperado,
    bool forzar = false,
  });

  /// Fotos de compras e inventario (por nombre de archivo).
  Future<void> subirFoto(SesionNube s, String nombre, Uint8List bytes);
  Future<Uint8List?> bajarFoto(SesionNube s, String nombre);
  Future<void> borrarFoto(SesionNube s, String nombre);
}

String _mensajeAuth(String codigo) {
  final c = codigo.split(' ').first.split(':').first.trim();
  return switch (c) {
    'EMAIL_NOT_FOUND' ||
    'INVALID_PASSWORD' ||
    'INVALID_LOGIN_CREDENTIALS' => 'Correo o contraseña incorrectos.',
    'EMAIL_EXISTS' => 'Ya existe una cuenta con ese correo. Iniciá sesión.',
    'WEAK_PASSWORD' => 'La contraseña debe tener al menos 6 caracteres.',
    'INVALID_EMAIL' => 'El correo no es válido.',
    'MISSING_PASSWORD' => 'Escribí la contraseña.',
    'USER_DISABLED' => 'Esta cuenta está desactivada.',
    'TOO_MANY_ATTEMPTS_TRY_LATER' => 'Demasiados intentos. Esperá unos minutos.',
    'TOKEN_EXPIRED' ||
    'INVALID_REFRESH_TOKEN' ||
    'USER_NOT_FOUND' => 'La sesión venció. Volvé a iniciar sesión.',
    _ => 'No se pudo completar ($c).',
  };
}

/// Codificación de los datos: JSON → gzip → base64 (en trozos).
String comprimir(String texto) => base64Encode(GZipEncoder().encode(utf8.encode(texto)));

String descomprimir(String base64) => utf8.decode(GZipDecoder().decodeBytes(base64Decode(base64)));

String _tokenNuevo() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

class FirebaseNube implements ServicioNube {
  FirebaseNube();

  /// Caracteres de base64 por trozo (≈780 KB), debajo del límite de 1 MiB por documento.
  static const tamanoTrozo = 780000;

  Future<(int, Map<String, dynamic>)> _pedir(
    String metodo,
    Uri url, {
    Object? cuerpo,
    String? token,
    bool formulario = false,
  }) async {
    // package:http funciona igual en Windows y en el navegador (versión web).
    final cliente = http.Client();
    try {
      final solicitud = http.Request(metodo, url);
      if (token != null) solicitud.headers['Authorization'] = 'Bearer $token';
      if (cuerpo != null) {
        solicitud.headers['Content-Type'] = formulario
            ? 'application/x-www-form-urlencoded; charset=utf-8'
            : 'application/json; charset=utf-8';
        solicitud.bodyBytes = formulario
            ? utf8.encode(cuerpo as String)
            : utf8.encode(jsonEncode(cuerpo));
      }
      final respuesta = await http.Response.fromStream(await cliente.send(solicitud))
          .timeout(const Duration(seconds: 60));
      final texto = utf8.decode(respuesta.bodyBytes);
      final json = texto.isEmpty ? <String, dynamic>{} : jsonDecode(texto);
      return (respuesta.statusCode, json is Map<String, dynamic> ? json : <String, dynamic>{});
    } on TimeoutException {
      throw const ErrorNube('La nube tardó demasiado en responder.', sinConexion: true);
    } on http.ClientException {
      throw const ErrorNube('Sin conexión a internet.', sinConexion: true);
    } finally {
      cliente.close();
    }
  }

  Future<SesionNube> _auth(String accion, String correo, String clave) async {
    final (codigo, json) = await _pedir(
      'POST',
      Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:$accion?key=$_apiKey'),
      cuerpo: {'email': correo.trim(), 'password': clave, 'returnSecureToken': true},
    );
    if (codigo != 200) {
      throw ErrorNube(_mensajeAuth(((json['error'] as Map?)?['message'] as String?) ?? '$codigo'));
    }
    return SesionNube(
      uid: json['localId'] as String,
      correo: (json['email'] as String?) ?? correo.trim(),
      idToken: json['idToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expira: DateTime.now().add(Duration(seconds: int.parse('${json['expiresIn'] ?? 3600}'))),
    );
  }

  @override
  Future<SesionNube> entrar(String correo, String clave) =>
      _auth('signInWithPassword', correo, clave);

  @override
  Future<SesionNube> registrar(String correo, String clave) => _auth('signUp', correo, clave);

  @override
  Future<SesionNube> refrescar(String refreshToken, String correo) async {
    final (codigo, json) = await _pedir(
      'POST',
      Uri.parse('https://securetoken.googleapis.com/v1/token?key=$_apiKey'),
      cuerpo: 'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(refreshToken)}',
      formulario: true,
    );
    if (codigo != 200) {
      throw ErrorNube(_mensajeAuth(((json['error'] as Map?)?['message'] as String?) ?? '$codigo'));
    }
    return SesionNube(
      uid: json['user_id'] as String,
      correo: correo,
      idToken: json['id_token'] as String,
      refreshToken: json['refresh_token'] as String,
      expira: DateTime.now().add(Duration(seconds: int.parse('${json['expires_in'] ?? 3600}'))),
    );
  }

  @override
  Future<void> recuperarClave(String correo) async {
    final (codigo, json) = await _pedir(
      'POST',
      Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:sendOobCode?key=$_apiKey'),
      cuerpo: {'requestType': 'PASSWORD_RESET', 'email': correo.trim()},
    );
    if (codigo != 200) {
      throw ErrorNube(_mensajeAuth(((json['error'] as Map?)?['message'] as String?) ?? '$codigo'));
    }
  }

  Uri _doc(String ruta) => Uri.parse(
    'https://firestore.googleapis.com/v1/projects/$_proyecto/databases/(default)/documents/$ruta',
  );

  void _revisar(int codigo, Map<String, dynamic> json) {
    if (codigo == 200) return;
    if (codigo == 403) {
      throw const ErrorNube(
        'La nube todavía no permite guardar los datos de Finance: hay que publicar las reglas '
        'de Firestore para "walletSync".',
        sinPermiso: true,
      );
    }
    if (codigo == 401) throw const ErrorNube('La sesión venció. Volvé a iniciar sesión.');
    final msg = (json['error'] as Map?)?['message'];
    throw ErrorNube('La nube respondió con un error ($codigo${msg == null ? '' : ': $msg'}).');
  }

  @override
  Future<MetaNube?> leerMeta(SesionNube s) async {
    final (codigo, json) = await _pedir('GET', _doc('$_coleccion/${s.uid}'), token: s.idToken);
    if (codigo == 404) return null;
    _revisar(codigo, json);
    final f = (json['fields'] as Map<String, dynamic>?) ?? const {};
    String? texto(String k) => (f[k] as Map?)?['stringValue'] as String?;
    final trozos = int.tryParse('${(f['trozos'] as Map?)?['integerValue'] ?? 0}') ?? 0;
    final fecha = (f['actualizado'] as Map?)?['timestampValue'] as String?;
    return MetaNube(
      token: texto('token') ?? '',
      trozos: trozos,
      actualizado: fecha == null ? null : DateTime.tryParse(fecha)?.toLocal(),
    );
  }

  @override
  Future<String> bajar(SesionNube s, MetaNube meta) async {
    final partes = await Future.wait([
      for (var i = 0; i < meta.trozos; i++)
        _pedir('GET', _doc('$_coleccion/${s.uid}/trozos/$i'), token: s.idToken),
    ]);
    final buffer = StringBuffer();
    for (final (codigo, json) in partes) {
      _revisar(codigo, json);
      final f = json['fields'] as Map<String, dynamic>;
      buffer.write((f['datos'] as Map)['stringValue'] as String);
    }
    return descomprimir(buffer.toString());
  }

  @override
  Future<MetaNube> subir(
    SesionNube s,
    String texto, {
    required String? tokenEsperado,
    bool forzar = false,
  }) async {
    final anterior = await leerMeta(s);
    if (!forzar && anterior?.token != tokenEsperado) throw const ConflictoNube();
    final datos = comprimir(texto);
    final trozos = <String>[
      for (var i = 0; i < datos.length; i += tamanoTrozo)
        datos.substring(i, min(i + tamanoTrozo, datos.length)),
    ];
    for (final (i, trozo) in trozos.indexed) {
      final (codigo, json) = await _pedir(
        'PATCH',
        _doc('$_coleccion/${s.uid}/trozos/$i'),
        token: s.idToken,
        cuerpo: {
          'fields': {
            'datos': {'stringValue': trozo},
          },
        },
      );
      _revisar(codigo, json);
    }
    // Si los datos se achicaron, borrar los trozos que sobran.
    for (var i = trozos.length; i < (anterior?.trozos ?? 0); i++) {
      final (codigo, json) = await _pedir(
        'DELETE',
        _doc('$_coleccion/${s.uid}/trozos/$i'),
        token: s.idToken,
      );
      if (codigo != 404) _revisar(codigo, json);
    }
    final token = _tokenNuevo();
    final ahora = DateTime.now().toUtc();
    final (codigo, json) = await _pedir(
      'PATCH',
      _doc('$_coleccion/${s.uid}'),
      token: s.idToken,
      cuerpo: {
        'fields': {
          'token': {'stringValue': token},
          'trozos': {'integerValue': '${trozos.length}'},
          'tamano': {'integerValue': '${texto.length}'},
          'actualizado': {'timestampValue': ahora.toIso8601String()},
        },
      },
    );
    _revisar(codigo, json);
    return MetaNube(token: token, trozos: trozos.length, actualizado: ahora.toLocal());
  }

  String _foto(SesionNube s, String id) => '$_coleccion/${s.uid}/trozos/$id';

  @override
  Future<void> subirFoto(SesionNube s, String nombre, Uint8List bytes) async {
    final datos = base64Encode(bytes);
    final partes = <String>[
      for (var i = 0; i < datos.length; i += tamanoTrozo)
        datos.substring(i, min(i + tamanoTrozo, datos.length)),
    ];
    for (final (i, parte) in partes.indexed) {
      final (codigo, json) = await _pedir(
        'PATCH',
        _doc(_foto(s, 'foto-$nombre-$i')),
        token: s.idToken,
        cuerpo: {
          'fields': {
            'datos': {'stringValue': parte},
          },
        },
      );
      _revisar(codigo, json);
    }
    final (codigo, json) = await _pedir(
      'PATCH',
      _doc(_foto(s, 'foto-$nombre')),
      token: s.idToken,
      cuerpo: {
        'fields': {
          'partes': {'integerValue': '${partes.length}'},
          'tamano': {'integerValue': '${bytes.length}'},
        },
      },
    );
    _revisar(codigo, json);
  }

  Future<int?> _partesFoto(SesionNube s, String nombre) async {
    final (codigo, json) = await _pedir('GET', _doc(_foto(s, 'foto-$nombre')), token: s.idToken);
    if (codigo == 404) return null;
    _revisar(codigo, json);
    final f = (json['fields'] as Map<String, dynamic>?) ?? const {};
    return int.tryParse('${(f['partes'] as Map?)?['integerValue'] ?? 0}') ?? 0;
  }

  @override
  Future<Uint8List?> bajarFoto(SesionNube s, String nombre) async {
    final partes = await _partesFoto(s, nombre);
    if (partes == null) return null;
    final buffer = StringBuffer();
    for (var i = 0; i < partes; i++) {
      final (codigo, json) = await _pedir(
        'GET',
        _doc(_foto(s, 'foto-$nombre-$i')),
        token: s.idToken,
      );
      _revisar(codigo, json);
      buffer.write(((json['fields'] as Map)['datos'] as Map)['stringValue'] as String);
    }
    return base64Decode(buffer.toString());
  }

  @override
  Future<void> borrarFoto(SesionNube s, String nombre) async {
    final partes = await _partesFoto(s, nombre);
    if (partes == null) return;
    for (var i = 0; i < partes; i++) {
      await _pedir('DELETE', _doc(_foto(s, 'foto-$nombre-$i')), token: s.idToken);
    }
    await _pedir('DELETE', _doc(_foto(s, 'foto-$nombre')), token: s.idToken);
  }
}

/// Reglas de Firestore que hay que agregar al proyecto para Finance (antes Finance 2.0 y Wallet).
const reglasWallet = '''    // Wallet: cada persona solo puede leer y escribir sus propios datos.
    match /walletSync/{uid} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
      match /trozos/{n} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }
    }''';

/// Huella rápida del contenido para saber si cambió desde la última sincronización.
///
/// FNV-1a de 64 bits calculado en 4 partes de 16 bits, para que dé exactamente lo mismo en
/// Windows y en el navegador (JavaScript no tiene enteros de 64 bits). El texto es el mismo
/// que daba la versión anterior con enteros de 64 bits (con signo, en hexadecimal).
String huella(String texto) {
  // 0xcbf29ce484222325, de la parte baja a la alta.
  var h0 = 0x2325, h1 = 0x8422, h2 = 0x9ce4, h3 = 0xcbf2;
  // Primo FNV 0x100000001b3: partes 0x01b3, 0, 0x0100, 0.
  for (final b in utf8.encode(texto)) {
    h0 ^= b;
    final r0 = h0 * 0x1b3;
    final r1 = h1 * 0x1b3 + (r0 >> 16);
    final r2 = h2 * 0x1b3 + h0 * 0x100 + (r1 >> 16);
    final r3 = h3 * 0x1b3 + h1 * 0x100 + (r2 >> 16);
    h0 = r0 & 0xffff;
    h1 = r1 & 0xffff;
    h2 = r2 & 0xffff;
    h3 = r3 & 0xffff;
  }
  final v = (BigInt.from((h3 << 16) | h2) << 32) | BigInt.from((h1 << 16) | h0);
  final conSigno = h3 >= 0x8000 ? v - (BigInt.one << 64) : v;
  return '${conSigno.toRadixString(16)}-${texto.length}';
}
