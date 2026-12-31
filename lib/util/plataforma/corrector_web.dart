import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ortografia.dart' show Diccionario;

/// En la versión web no hay diccionarios de Windows: el corrector queda apagado.
class CorrectorOrtografico extends SpellCheckService {
  CorrectorOrtografico._();

  static final instancia = CorrectorOrtografico._();

  bool activo = false;
  Set<Diccionario> diccionarios = {...Diccionario.values};

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) async =>
      null;

  bool instalado(Diccionario d) => false;

  void agregar(String palabra) {}
}
