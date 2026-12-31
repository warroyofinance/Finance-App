import 'dart:typed_data';

import 'plataforma/disco_io.dart' if (dart.library.js_interop) 'plataforma/disco_web.dart';

/// Dónde se guardan los datos: archivos en la computadora o el almacenamiento del navegador
/// (versión web, ej. en el teléfono). Las rutas son relativas a la carpeta de la app y usan
/// "/" (ej. `usuarios/<uid>/finanzas.json`).
abstract class Disco {
  /// [base] es la carpeta de la app en la computadora (en la web no se usa).
  factory Disco(Future<String> Function() base) => crearDisco(base);

  Future<String?> leer(String ruta);
  Future<void> escribir(String ruta, String texto);
  Future<Uint8List?> leerBytes(String ruta);
  Future<void> escribirBytes(String ruta, Uint8List bytes);
  Future<bool> existe(String ruta);
  Future<void> borrar(String ruta);

  /// Nombres de los archivos dentro de [carpeta] (sin subcarpetas).
  Future<List<String>> listar(String carpeta);

  /// Ruta real en la computadora (null en la web).
  Future<String?> rutaReal(String ruta);
}

/// Une partes de una ruta relativa ("" se ignora).
String unir(List<String> partes) => partes.where((p) => p.isNotEmpty).join('/');
