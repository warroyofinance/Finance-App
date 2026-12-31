import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../util/imagenes.dart';

/// Foto guardada de una compra o artículo. Se muestra completa desde el archivo original (sin
/// reducirla ni recortarla) para que se vea nítida; clic para verla en grande.
class ImagenGuardada extends StatelessWidget {
  const ImagenGuardada({
    super.key,
    required this.store,
    required this.nombre,
    this.alto = 160,
    this.icono = Icons.image_outlined,
    this.ampliable = true,
    this.ajustada = false,
  });

  final FinanzasStore store;

  /// Archivo de la imagen; null muestra el ícono.
  final String? nombre;
  final double alto;
  final IconData icono;
  final bool ampliable;

  /// Ocupa todo el ancho con la altura que pida la foto (hasta [alto]), sin franjas a los lados.
  final bool ajustada;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final vacio = Container(
      height: alto,
      color: tema.colorScheme.primary.withValues(alpha: 0.06),
      alignment: Alignment.center,
      child: Icon(icono, size: alto * 0.3, color: tema.colorScheme.primary.withValues(alpha: 0.5)),
    );
    final n = nombre;
    if (n == null) return vacio;
    // En la computadora se lee del archivo; en la web, del almacenamiento del navegador.
    Widget foto({required BoxFit fit, double? width}) => kIsWeb
        ? _FotoWeb(store: store, nombre: n, fit: fit, width: width, vacio: vacio)
        : Image.file(
            store.archivoImagen(n),
            width: width,
            fit: fit,
            filterQuality: FilterQuality.medium,
            isAntiAlias: true,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => vacio,
          );
    // Completa y con sus proporciones (sin recortarla ni estirarla), sobre un fondo suave.
    final imagen = ajustada
        ? ConstrainedBox(
            constraints: BoxConstraints(maxHeight: alto),
            child: foto(fit: BoxFit.cover, width: double.infinity),
          )
        : Container(
            height: alto,
            width: double.infinity,
            color: tema.colorScheme.primary.withValues(alpha: 0.04),
            child: foto(fit: BoxFit.contain),
          );
    if (!ampliable) return imagen;
    return MouseRegion(
      cursor: SystemMouseCursors.zoomIn,
      child: GestureDetector(
        onTap: () async {
          final Image grande;
          if (kIsWeb) {
            final bytes = await store.leerImagen(n);
            if (bytes == null) return;
            grande = Image.memory(bytes, filterQuality: FilterQuality.medium);
          } else {
            grande = Image.file(store.archivoImagen(n), filterQuality: FilterQuality.medium);
          }
          if (context.mounted) verImagen(context, grande);
        },
        child: imagen,
      ),
    );
  }
}

/// Foto en la versión web (se lee una vez y queda en memoria).
class _FotoWeb extends StatelessWidget {
  const _FotoWeb({
    required this.store,
    required this.nombre,
    required this.fit,
    required this.vacio,
    this.width,
  });

  final FinanzasStore store;
  final String nombre;
  final BoxFit fit;
  final double? width;
  final Widget vacio;

  static final _leidas = <String, Future<Uint8List?>>{};

  @override
  Widget build(BuildContext context) {
    final futuro = _leidas.putIfAbsent(nombre, () async {
      final bytes = await store.leerImagen(nombre);
      // Si todavía no llegó de la nube, se vuelve a intentar en el próximo dibujo.
      if (bytes == null) _leidas.remove(nombre);
      return bytes;
    });
    return FutureBuilder<Uint8List?>(
      future: futuro,
      builder: (context, s) {
        final bytes = s.data;
        if (bytes == null) {
          return s.connectionState == ConnectionState.done ? vacio : const SizedBox.shrink();
        }
        return Image.memory(
          bytes,
          width: width,
          fit: fit,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => vacio,
        );
      },
    );
  }
}

/// Muestra la imagen en grande (con zoom usando la rueda o pellizcando).
Future<void> verImagen(BuildContext context, Image imagen) => abrirVentana<void>(
  context: context,
  barrierColor: Colors.black87,
  builder: (ctx) => Dialog.fullscreen(
    backgroundColor: Colors.transparent,
    child: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => Navigator.pop(ctx),
            child: InteractiveViewer(maxScale: 6, child: Center(child: imagen)),
          ),
        ),
        Positioned(
          top: 16,
          right: 16,
          child: IconButton.filledTonal(
            tooltip: 'Cerrar',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(ctx),
          ),
        ),
      ],
    ),
  ),
);

/// Imagen que se está editando en un formulario: la que ya estaba guardada o una nueva
/// elegida (que se guarda al confirmar el formulario).
class ImagenEnEdicion {
  ImagenEnEdicion(this.guardada);

  /// Archivo ya guardado (null si no tiene o si se quitó).
  String? guardada;
  Uint8List? nueva;
  String? extensionNueva;

  bool get tieneImagen => guardada != null || nueva != null;

  /// Guarda la nueva (si hay) y devuelve el nombre del archivo final.
  Future<String?> confirmar(FinanzasStore store) async {
    if (nueva != null) return store.guardarImagen(nueva!, extensionNueva ?? 'png');
    return guardada;
  }
}

/// Campo de formulario para elegir, cambiar o quitar la foto (PNG, JPG o WEBP).
class CampoImagen extends StatefulWidget {
  const CampoImagen({super.key, required this.store, required this.imagen, this.alto = 180});

  final FinanzasStore store;
  final ImagenEnEdicion imagen;
  final double alto;

  @override
  State<CampoImagen> createState() => _CampoImagenState();
}

class _CampoImagenState extends State<CampoImagen> {
  Future<void> _elegir() async {
    final elegida = await elegirImagenOriginal();
    if (elegida == null) return;
    setState(() {
      widget.imagen
        ..nueva = elegida.bytes
        ..extensionNueva = elegida.extension;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final img = widget.imagen;
    final Widget vista;
    if (img.nueva != null) {
      final memoria = Container(
        height: widget.alto,
        width: double.infinity,
        color: tema.colorScheme.primary.withValues(alpha: 0.04),
        child: Image.memory(img.nueva!, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      );
      vista = GestureDetector(
        onTap: () => verImagen(context, Image.memory(img.nueva!)),
        child: memoria,
      );
    } else {
      vista = ImagenGuardada(store: widget.store, nombre: img.guardada, alto: widget.alto);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: img.tieneImagen
              ? vista
              : InkWell(
                  onTap: _elegir,
                  child: Container(
                    height: widget.alto * 0.6,
                    decoration: BoxDecoration(
                      color: tema.colorScheme.primary.withValues(alpha: 0.05),
                      border: Border.all(color: tema.colorScheme.outlineVariant),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined, color: tema.colorScheme.primary),
                        const SizedBox(height: 6),
                        Text('Agregar foto (PNG, JPG o WEBP)', style: tema.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
        ),
        if (img.tieneImagen)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: _elegir,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('Cambiar'),
              ),
              TextButton.icon(
                onPressed: () => setState(() {
                  img
                    ..guardada = null
                    ..nueva = null;
                }),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Quitar'),
              ),
            ],
          ),
      ],
    );
  }
}
