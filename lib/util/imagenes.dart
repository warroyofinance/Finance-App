import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

/// Formatos de imagen que se pueden cargar (incluye .webp de imágenes bajadas de internet).
const tiposImagen = XTypeGroup(
  label: 'Imágenes (PNG, JPG, WEBP)',
  extensions: ['png', 'jpg', 'jpeg', 'webp'],
);

/// Abre el selector de archivos y devuelve los bytes de la imagen elegida (o null).
Future<Uint8List?> elegirImagen() async {
  final archivo = await openFile(acceptedTypeGroups: const [tiposImagen]);
  return archivo?.readAsBytes();
}

/// Recorta la imagen al centro en forma cuadrada y la reduce a [lado] px (PNG).
Future<Uint8List> cuadradoPng(Uint8List bytes, {int lado = 256}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final original = (await codec.getNextFrame()).image;
  final corte = original.width < original.height ? original.width : original.height;
  final origen = ui.Rect.fromLTWH(
    (original.width - corte) / 2,
    (original.height - corte) / 2,
    corte.toDouble(),
    corte.toDouble(),
  );
  final grabadora = ui.PictureRecorder();
  ui.Canvas(grabadora).drawImageRect(
    original,
    origen,
    ui.Rect.fromLTWH(0, 0, lado.toDouble(), lado.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.high,
  );
  final resultado = await grabadora.endRecording().toImage(lado, lado);
  final png = await resultado.toByteData(format: ui.ImageByteFormat.png);
  original.dispose();
  resultado.dispose();
  return png!.buffer.asUint8List();
}

/// Elige una foto y la devuelve lista para guardar como foto de perfil (PNG base64).
Future<String?> elegirFotoPerfil() async {
  final bytes = await elegirImagen();
  if (bytes == null) return null;
  return base64Encode(await cuadradoPng(bytes));
}

/// Elige una imagen y devuelve sus bytes originales con la extensión (png, jpg, webp).
Future<({Uint8List bytes, String extension})?> elegirImagenOriginal() async {
  final archivo = await openFile(acceptedTypeGroups: const [tiposImagen]);
  if (archivo == null) return null;
  final punto = archivo.name.lastIndexOf('.');
  final extension = punto < 0 ? 'png' : archivo.name.substring(punto + 1).toLowerCase();
  return (bytes: await archivo.readAsBytes(), extension: extension == 'jpeg' ? 'jpg' : extension);
}
