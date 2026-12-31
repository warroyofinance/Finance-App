import 'package:flutter/material.dart';

import '../util/texto.dart';
import 'tarjeta.dart';

/// Tarjeta pequeña con un número destacado (total, saldo, etc.).
class TarjetaDato extends StatelessWidget {
  const TarjetaDato({
    super.key,
    required this.titulo,
    required this.valor,
    required this.icono,
    required this.color,
    this.detalle,
  });

  final String titulo;
  final String valor;
  final IconData icono;
  final Color color;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // En el teléfono van de a dos por fila: un poco más compactas.
    return _tarjeta(tema, MediaQuery.sizeOf(context).width < 600);
  }

  Widget _tarjeta(ThemeData tema, bool angosta) {
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(angosta ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(angosta ? 5 : 6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icono, size: angosta ? 16 : 18, color: color),
                ),
                SizedBox(width: angosta ? 8 : 10),
                Flexible(
                  child: Text(
                    enTitulo(titulo),
                    style: tema.textTheme.labelLarge?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: angosta ? 10 : 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                valor,
                style: (angosta ? tema.textTheme.titleMedium : tema.textTheme.titleLarge)?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Distribuye tarjetas en columnas según el ancho disponible.
class FilaTarjetas extends StatelessWidget {
  const FilaTarjetas({super.key, required this.children, this.anchoMinimo = 200});

  final List<Widget> children;
  final double anchoMinimo;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const espacio = 12.0;
        final columnas = ((c.maxWidth + espacio) / (anchoMinimo + espacio)).floor().clamp(
          1,
          children.length,
        );
        // Teléfono: de a dos por fila (como las apps de finanzas), no una debajo de otra, y
        // las dos de cada fila con la misma altura aunque un título ocupe dos líneas.
        if (c.maxWidth < 600 && children.length > 1) {
          return Column(
            children: [
              for (var i = 0; i < children.length; i += 2) ...[
                if (i > 0) const SizedBox(height: espacio),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: children[i]),
                      const SizedBox(width: espacio),
                      Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
                    ],
                  ),
                ),
              ],
            ],
          );
        }
        final ancho = (c.maxWidth - espacio * (columnas - 1)) / columnas;
        return Wrap(
          spacing: espacio,
          runSpacing: espacio,
          children: [for (final w in children) SizedBox(width: ancho, child: w)],
        );
      },
    );
  }
}

/// Título de sección dentro de una página.
class TituloSeccion extends StatelessWidget {
  const TituloSeccion(this.texto, {super.key, this.accion});

  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
      child: Row(
        children: [
          Expanded(child: Text(enTitulo(texto), style: Theme.of(context).textTheme.titleMedium)),
          ?accion,
        ],
      ),
    );
  }
}

/// Mensaje para listas vacías.
class Vacio extends StatelessWidget {
  const Vacio({super.key, required this.icono, required this.titulo, this.detalle});

  final IconData icono;
  final String titulo;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: [
            Icon(icono, size: 44, color: tema.colorScheme.outline),
            const SizedBox(height: 12),
            Text(titulo, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
