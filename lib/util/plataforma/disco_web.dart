import 'dart:convert';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../disco.dart';

Disco crearDisco(Future<String> Function() base) => _DiscoNavegador();

/// Almacenamiento del navegador (localStorage). Las fotos grandes que no caben quedan solo
/// en memoria mientras la página está abierta (se vuelven a bajar de la nube).
class _DiscoNavegador implements Disco {
  static const _prefijo = 'finance:';
  static final _memoria = <String, Uint8List>{};

  web.Storage get _ls => web.window.localStorage;

  @override
  Future<String?> leer(String ruta) async => _ls.getItem('$_prefijo$ruta');

  @override
  Future<void> escribir(String ruta, String texto) async => _ls.setItem('$_prefijo$ruta', texto);

  @override
  Future<Uint8List?> leerBytes(String ruta) async {
    final m = _memoria[ruta];
    if (m != null) return m;
    final t = _ls.getItem('${_prefijo}b:$ruta');
    return t == null ? null : base64Decode(t);
  }

  @override
  Future<void> escribirBytes(String ruta, Uint8List bytes) async {
    _memoria[ruta] = bytes;
    try {
      if (bytes.length < 400000) _ls.setItem('${_prefijo}b:$ruta', base64Encode(bytes));
    } catch (_) {
      // Sin espacio: queda en memoria.
    }
  }

  @override
  Future<bool> existe(String ruta) async {
    if (_memoria.containsKey(ruta) ||
        _ls.getItem('$_prefijo$ruta') != null ||
        _ls.getItem('${_prefijo}b:$ruta') != null) {
      return true;
    }
    // Carpeta: alguna clave que empiece con la ruta.
    for (var i = 0; i < _ls.length; i++) {
      final k = _ls.key(i) ?? '';
      if (k.startsWith('$_prefijo$ruta/') || k.startsWith('${_prefijo}b:$ruta/')) return true;
    }
    return false;
  }

  @override
  Future<void> borrar(String ruta) async {
    _memoria.remove(ruta);
    _ls.removeItem('$_prefijo$ruta');
    _ls.removeItem('${_prefijo}b:$ruta');
  }

  @override
  Future<List<String>> listar(String carpeta) async {
    final nombres = <String>{};
    void agregar(String resto) {
      if (resto.isNotEmpty && !resto.contains('/')) nombres.add(resto);
    }

    for (final k in _memoria.keys) {
      if (k.startsWith('$carpeta/')) agregar(k.substring(carpeta.length + 1));
    }
    for (var i = 0; i < _ls.length; i++) {
      final k = _ls.key(i) ?? '';
      for (final p in ['$_prefijo$carpeta/', '${_prefijo}b:$carpeta/']) {
        if (k.startsWith(p)) agregar(k.substring(p.length));
      }
    }
    return nombres.toList();
  }

  @override
  Future<String?> rutaReal(String ruta) async => null;
}
