import 'dart:io';
import 'dart:typed_data';

import '../disco.dart';

Disco crearDisco(Future<String> Function() base) => _DiscoArchivos(base);

class _DiscoArchivos implements Disco {
  _DiscoArchivos(this._base);

  final Future<String> Function() _base;

  Future<String> _ruta(String ruta) async {
    final sep = Platform.pathSeparator;
    final b = await _base();
    return ruta.isEmpty ? b : '$b$sep${ruta.replaceAll('/', sep)}';
  }

  Future<File> _archivo(String ruta) async => File(await _ruta(ruta));

  @override
  Future<String?> leer(String ruta) async {
    final f = await _archivo(ruta);
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> escribir(String ruta, String texto) async {
    final f = await _archivo(ruta);
    await f.parent.create(recursive: true);
    await _reemplazar(f, (t) => t.writeAsString(texto, flush: true));
  }

  /// Escribe en un archivo temporal y después lo pone en lugar del original de un solo paso:
  /// si la app se cierra a la mitad, el original queda intacto (nunca vacío ni a medias).
  Future<void> _reemplazar(File f, Future<void> Function(File) escribir) async {
    final temporal = File('${f.path}.guardando');
    await escribir(temporal);
    await temporal.rename(f.path);
  }

  @override
  Future<Uint8List?> leerBytes(String ruta) async {
    final f = await _archivo(ruta);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> escribirBytes(String ruta, Uint8List bytes) async {
    final f = await _archivo(ruta);
    await f.parent.create(recursive: true);
    await _reemplazar(f, (t) => t.writeAsBytes(bytes, flush: true));
  }

  @override
  Future<bool> existe(String ruta) async {
    final r = await _ruta(ruta);
    return await File(r).exists() || await Directory(r).exists();
  }

  @override
  Future<void> borrar(String ruta) async {
    final f = await _archivo(ruta);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<List<String>> listar(String carpeta) async {
    final d = Directory(await _ruta(carpeta));
    if (!await d.exists()) return const [];
    return [
      await for (final e in d.list())
        if (e is File) e.uri.pathSegments.last,
    ];
  }

  @override
  Future<String?> rutaReal(String ruta) => _ruta(ruta);
}
