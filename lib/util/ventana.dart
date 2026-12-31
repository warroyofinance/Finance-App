import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import 'navegador.dart';
import 'tema.dart';

TemaApp? _iconoPuesto;

/// Pone el ícono del tema en la ventana y la barra de tareas de Windows (en la web, en la
/// pestaña del navegador) y en los accesos directos del escritorio, menú Inicio y anclados.
void iconoDeVentana(TemaApp tema) {
  if (_iconoPuesto == tema) return;
  _iconoPuesto = tema;
  if (kIsWeb) {
    ponerFavicon('assets/${tema.rutaIcono}');
    return;
  }
  if (!Platform.isWindows) return;
  final carpeta = File(Platform.resolvedExecutable).parent.path;
  final ruta = [
    carpeta,
    'data',
    'flutter_assets',
    'assets',
    'iconos',
    '${tema.icono}.ico',
  ].join(r'\');
  const MethodChannel('finance/ventana')
      .invokeMethod<bool>('icono', ruta)
      .catchError((Object _) => false); // en las pruebas no hay ventana
}
