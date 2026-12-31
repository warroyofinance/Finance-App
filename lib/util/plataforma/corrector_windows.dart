import 'dart:ffi';
import 'dart:io' show Platform;

import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:win32/win32.dart';

import '../ortografia.dart' show Diccionario;

/// Corrector ortográfico que usa los diccionarios de Windows (los mismos de Word/Edge).
/// Una palabra se marca como mal escrita solo si NINGÚN diccionario activo la reconoce,
/// así se puede escribir en español y en inglés en el mismo campo.
class CorrectorOrtografico extends SpellCheckService {
  CorrectorOrtografico._();

  static final instancia = CorrectorOrtografico._();

  bool activo = true;
  Set<Diccionario> diccionarios = {Diccionario.espanol, Diccionario.ingles};

  bool _fabricaIntentada = false;
  ISpellCheckerFactory? _fabrica;
  final Map<Diccionario, ISpellChecker?> _correctores = {};

  ISpellCheckerFactory? get _obtenerFabrica {
    if (_fabricaIntentada) return _fabrica;
    _fabricaIntentada = true;
    if (!Platform.isWindows) return null;
    try {
      CoInitializeEx(COINIT_APARTMENTTHREADED);
      _fabrica = createInstance<ISpellCheckerFactory>(SpellCheckerFactory);
    } catch (_) {
      _fabrica = null;
    }
    return _fabrica;
  }

  ISpellChecker? _corrector(Diccionario d) {
    if (_correctores.containsKey(d)) return _correctores[d];
    ISpellChecker? encontrado;
    final fabrica = _obtenerFabrica;
    if (fabrica != null) {
      for (final etiqueta in d.etiquetas) {
        final p = etiqueta.toPcwstr();
        try {
          if (fabrica.isSupported(p)) {
            encontrado = fabrica.createSpellChecker(p);
            if (encontrado != null) break;
          }
        } catch (_) {
          // Esta variante no está instalada; probar la siguiente.
        } finally {
          free(p);
        }
      }
    }
    return _correctores[d] = encontrado;
  }

  /// Diccionarios activos que Windows tiene instalados.
  List<ISpellChecker> get _activos => [
    for (final d in Diccionario.values)
      if (diccionarios.contains(d)) ?_corrector(d),
  ];

  /// Si el diccionario está instalado en Windows (para mostrarlo en Configuración).
  bool instalado(Diccionario d) => _corrector(d) != null;

  /// Rangos (inicio, fin) de palabras que el corrector marca, con reemplazo directo si lo hay.
  Map<(int, int), String?> _errores(ISpellChecker c, String texto) {
    final errores = <(int, int), String?>{};
    final p = texto.toPcwstr();
    final salida = calloc<VTablePointer>();
    try {
      final lista = c.check(p);
      if (lista == null) return errores;
      while (lista.next(salida).code == 0) {
        final e = ISpellingError(salida.value);
        final accion = e.correctiveAction;
        if (accion == CORRECTIVE_ACTION_GET_SUGGESTIONS || accion == CORRECTIVE_ACTION_REPLACE) {
          String? reemplazo;
          if (accion == CORRECTIVE_ACTION_REPLACE) {
            final r = e.replacement;
            reemplazo = r.toDartString();
            CoTaskMemFree(r);
          }
          errores[(e.startIndex, e.startIndex + e.length)] = reemplazo;
        }
        e.release();
      }
      lista.release();
    } finally {
      free(p);
      free(salida);
    }
    return errores;
  }

  List<String> _sugerencias(ISpellChecker c, String palabra) {
    final resultado = <String>[];
    final p = palabra.toPcwstr();
    final salida = calloc<Pointer<Utf16>>();
    try {
      final lista = c.suggest(p);
      if (lista == null) return resultado;
      while (resultado.length < 6 && lista.next(1, salida, null).code == 0) {
        resultado.add(salida.value.toDartString());
        CoTaskMemFree(salida.value);
      }
      lista.release();
    } finally {
      free(p);
      free(salida);
    }
    return resultado;
  }

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) async {
    if (!activo || text.trim().isEmpty) return const [];
    final correctores = _activos;
    if (correctores.isEmpty) return const [];
    try {
      // Mal escrita = la marcan todos los diccionarios activos.
      final porCorrector = [for (final c in correctores) _errores(c, text)];
      final comunes = porCorrector.first.keys.where(
        (rango) => porCorrector.every((e) => e.containsKey(rango)),
      );
      return [
        for (final (inicio, fin) in comunes)
          SuggestionSpan(TextRange(start: inicio, end: fin), () {
            final palabra = text.substring(inicio, fin);
            final opciones = <String>{};
            for (var i = 0; i < correctores.length; i++) {
              final directo = porCorrector[i][(inicio, fin)];
              if (directo != null) opciones.add(directo);
              opciones.addAll(_sugerencias(correctores[i], palabra));
            }
            return opciones.take(6).toList();
          }()),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Agrega la palabra al diccionario personal de Windows (idioma principal activo).
  void agregar(String palabra) {
    final c = _activos.firstOrNull;
    if (c == null) return;
    final p = palabra.toPcwstr();
    try {
      c.add(p);
    } catch (_) {
      // Sin permisos para el diccionario personal: se ignora.
    } finally {
      free(p);
    }
  }
}
