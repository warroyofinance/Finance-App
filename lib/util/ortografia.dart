import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'plataforma/corrector_windows.dart'
    if (dart.library.js_interop) 'plataforma/corrector_web.dart';

export 'plataforma/corrector_windows.dart'
    if (dart.library.js_interop) 'plataforma/corrector_web.dart';

enum Diccionario {
  espanol('Español', ['es-CR', 'es-ES', 'es-MX', 'es-419', 'es-US', 'es']),
  ingles('Inglés', ['en-US', 'en-GB', 'en']);

  const Diccionario(this.nombre, this.etiquetas);

  final String nombre;

  /// Variantes del idioma a probar, en orden de preferencia.
  final List<String> etiquetas;
}

const _estiloMalEscrito = TextStyle(
  decoration: TextDecoration.underline,
  decorationColor: Color(0xFFE11D48),
  decorationStyle: TextDecorationStyle.wavy,
);

/// Configuración para los campos de texto libre (descripciones, nombres, notas).
SpellCheckConfiguration ortografia() {
  final c = CorrectorOrtografico.instancia;
  if (kIsWeb || !c.activo || !Platform.isWindows) return const SpellCheckConfiguration.disabled();
  return SpellCheckConfiguration(spellCheckService: c, misspelledTextStyle: _estiloMalEscrito);
}

/// Menú del clic derecho: correcciones de la palabra bajo el mouse + copiar/pegar/etc.
Widget menuConCorrecciones(BuildContext context, EditableTextState estado) {
  final valor = estado.currentTextEditingValue;
  // En Windows el clic derecho no mueve el cursor si el campo ya tenía foco:
  // se busca la palabra en el punto donde se hizo clic.
  final clic = estado.renderEditable.lastSecondaryTapDownPosition;
  final indice = clic != null
      ? estado.renderEditable.getPositionForPoint(clic).offset
      : valor.selection.baseOffset;
  var span = estado.findSuggestionSpanAtCursorIndex(indice);
  // Si se hizo clic justo al final de la palabra.
  span ??= indice > 0 ? estado.findSuggestionSpanAtCursorIndex(indice - 1) : null;

  final items = <ContextMenuButtonItem>[];
  if (span != null && span.range.end <= valor.text.length) {
    final rango = span.range;
    final palabra = valor.text.substring(rango.start, rango.end);
    if (span.suggestions.isEmpty) {
      items.add(const ContextMenuButtonItem(label: 'Sin sugerencias', onPressed: null));
    }
    for (final sugerencia in span.suggestions) {
      items.add(
        ContextMenuButtonItem(
          label: sugerencia,
          onPressed: () {
            estado.userUpdateTextEditingValue(
              TextEditingValue(
                text: valor.text.replaceRange(rango.start, rango.end, sugerencia),
                selection: TextSelection.collapsed(offset: rango.start + sugerencia.length),
              ),
              SelectionChangedCause.toolbar,
            );
            estado.hideToolbar();
          },
        ),
      );
    }
    items.add(
      ContextMenuButtonItem(
        label: 'Agregar "$palabra" al diccionario',
        onPressed: () {
          CorrectorOrtografico.instancia.agregar(palabra);
          // Quitar el subrayado ya, sin esperar a que se vuelva a escribir.
          final resultados = estado.spellCheckResults;
          if (resultados != null) {
            estado.spellCheckResults = SpellCheckResults(resultados.spellCheckedText, [
              for (final s in resultados.suggestionSpans)
                if (s.range != rango) s,
            ]);
          }
          estado.userUpdateTextEditingValue(
            valor.copyWith(selection: TextSelection.collapsed(offset: rango.end)),
            SelectionChangedCause.toolbar,
          );
          estado.hideToolbar();
        },
      ),
    );
  }
  items.addAll(estado.contextMenuButtonItems);
  return AdaptiveTextSelectionToolbar.buttonItems(
    anchors: estado.contextMenuAnchors,
    buttonItems: items,
  );
}
