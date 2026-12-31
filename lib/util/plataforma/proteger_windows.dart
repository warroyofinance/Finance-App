import 'dart:ffi';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// Cifra datos con DPAPI de Windows (solo tu usuario de Windows en esta computadora los puede
/// descifrar). Se usa para recordar la sesión de la nube sin guardar el token en texto plano.
/// Devuelve null si no se pudo (o si no es Windows).
Uint8List? protegerDatos(Uint8List datos) => _dpapi(datos, cifrar: true);

Uint8List? desprotegerDatos(Uint8List datos) => _dpapi(datos, cifrar: false);

const _sinVentanas = 0x1; // CRYPTPROTECT_UI_FORBIDDEN

Uint8List? _dpapi(Uint8List datos, {required bool cifrar}) {
  if (!Platform.isWindows) return null;
  return using((arena) {
    final entrada = arena<CRYPT_INTEGER_BLOB>();
    final buffer = arena<Uint8>(datos.isEmpty ? 1 : datos.length);
    buffer.asTypedList(datos.length).setAll(0, datos);
    entrada.ref
      ..cbData = datos.length
      ..pbData = buffer;
    final salida = arena<CRYPT_INTEGER_BLOB>();
    final ok = cifrar
        ? CryptProtectData(entrada, null, null, null, _sinVentanas, salida).value
        : CryptUnprotectData(entrada, null, null, null, _sinVentanas, salida).value;
    if (!ok) return null;
    final resultado = Uint8List.fromList(salida.ref.pbData.asTypedList(salida.ref.cbData));
    LocalFree(HLOCAL(salida.ref.pbData));
    return resultado;
  });
}
