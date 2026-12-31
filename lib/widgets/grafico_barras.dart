import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../data/finanzas_store.dart';
import '../util/colores.dart';
import '../util/formato.dart';

final _compacto = NumberFormat.compact(locale: 'es');

/// Barras agrupadas de ingresos vs gastos por mes.
class GraficoBarras extends StatelessWidget {
  const GraficoBarras({super.key, required this.datos});

  final List<ResumenMes> datos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _leyenda('Ingresos', colorIngreso, tema),
            const SizedBox(width: 16),
            _leyenda('Gastos', colorEgreso, tema),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 220,
          child: CustomPaint(
            size: Size.infinite,
            painter: _BarrasPainter(
              datos: datos,
              estiloTexto: tema.textTheme.bodySmall!.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
              colorGuia: tema.dividerTheme.color ?? tema.dividerColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _leyenda(String texto, Color color, ThemeData tema) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 6),
      Text(texto, style: tema.textTheme.bodySmall),
    ],
  );
}

class _BarrasPainter extends CustomPainter {
  _BarrasPainter({required this.datos, required this.estiloTexto, required this.colorGuia});

  final List<ResumenMes> datos;
  final TextStyle estiloTexto;
  final Color colorGuia;

  TextPainter _texto(String t) => TextPainter(
    text: TextSpan(text: t, style: estiloTexto),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (datos.isEmpty) return;
    final maximo = datos.fold<double>(0, (m, d) => math.max(m, math.max(d.ingresos, d.gastos)));
    final tope = maximo <= 0 ? 1.0 : maximo * 1.1;

    const margenIzq = 52.0;
    const margenInf = 24.0;
    final alto = size.height - margenInf;
    final ancho = size.width - margenIzq;

    // Líneas guía con su valor.
    final guia = Paint()
      ..color = colorGuia
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = alto - alto * i / 3;
      canvas.drawLine(Offset(margenIzq, y), Offset(size.width, y), guia);
      final etiqueta = _texto('₡${_compacto.format(tope * i / 3)}');
      etiqueta.paint(canvas, Offset(margenIzq - etiqueta.width - 8, y - etiqueta.height / 2));
    }

    final anchoGrupo = ancho / datos.length;
    final anchoBarra = math.min(22.0, anchoGrupo * 0.28);
    final pincel = Paint();
    for (var i = 0; i < datos.length; i++) {
      final d = datos[i];
      final centro = margenIzq + anchoGrupo * (i + 0.5);
      void barra(double valor, double x, Color color) {
        final h = alto * valor / tope;
        if (h <= 0) return;
        pincel.color = color;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, alto - h, anchoBarra, h),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          pincel,
        );
      }

      barra(d.ingresos, centro - anchoBarra - 2, colorIngreso);
      barra(d.gastos, centro + 2, colorEgreso);
      final mes = _texto(mesCorto(d.mes));
      mes.paint(canvas, Offset(centro - mes.width / 2, alto + 6));
    }
  }

  @override
  bool shouldRepaint(_BarrasPainter old) => old.datos != datos;
}
