import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../util/formato.dart';

const _paleta = [
  Color(0xFF3B6FD8),
  Color(0xFF2563EB),
  Color(0xFFD97706),
  Color(0xFF9333EA),
  Color(0xFFDB2777),
  Color(0xFF65A30D),
  Color(0xFF0891B2),
  Color(0xFF78716C),
];

/// Dona de montos por categoría con leyenda. Más de 7 categorías se agrupan en "Otras".
class DonaCategorias extends StatelessWidget {
  const DonaCategorias({super.key, required this.datos, required this.textoVacio});

  final List<MapEntry<String, double>> datos;
  final String textoVacio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (datos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            textoVacio,
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }

    var segmentos = datos;
    if (datos.length > _paleta.length) {
      final resto = datos.skip(_paleta.length - 1).fold<double>(0, (s, e) => s + e.value);
      segmentos = [...datos.take(_paleta.length - 1), MapEntry('Otras', resto)];
    }
    final total = segmentos.fold<double>(0, (s, e) => s + e.value);

    return Column(
      children: [
        SizedBox(
          height: 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size.square(180),
                painter: _DonaPainter(
                  valores: segmentos.map((e) => e.value / total).toList(),
                  fondo: tema.colorScheme.surface,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Total', style: tema.textTheme.labelMedium),
                  Text(
                    dinero(total),
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < segmentos.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: _paleta[i], shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(segmentos[i].key)),
                Text(
                  '${(segmentos[i].value / total * 100).round()}%',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Text(dinero(segmentos[i].value)),
              ],
            ),
          ),
      ],
    );
  }
}

class _DonaPainter extends CustomPainter {
  _DonaPainter({required this.valores, required this.fondo});

  final List<double> valores;
  final Color fondo;

  @override
  void paint(Canvas canvas, Size size) {
    const grosor = 26.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - grosor / 2,
    );
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor;
    // Pequeño espacio entre segmentos, solo si hay más de uno.
    final separacion = valores.length > 1 ? 0.03 : 0.0;
    var inicio = -math.pi / 2;
    for (var i = 0; i < valores.length; i++) {
      final barrido = valores[i] * 2 * math.pi;
      pincel.color = _paleta[i];
      canvas.drawArc(
        rect,
        inicio + separacion / 2,
        math.max(barrido - separacion, 0.001),
        false,
        pincel,
      );
      inicio += barrido;
    }
  }

  @override
  bool shouldRepaint(_DonaPainter old) => old.valores != valores || old.fondo != fondo;
}
