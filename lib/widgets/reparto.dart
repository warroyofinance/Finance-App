import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/finanzas_store.dart';
import '../models/movimiento.dart';
import '../screens/inicio/inicio_comun.dart' show visible;
import '../util/formato.dart';
import '../util/tema.dart';
import 'tarjeta.dart';

/// Colores suaves para repartir el dinero por categoría (texto oscuro encima).
const coloresReparto = [
  Color(0xFFC8E67A),
  Color(0xFF8FD3B6),
  Color(0xFFFFD36E),
  Color(0xFFF6B6C8),
  Color(0xFF9CC9FF),
  Color(0xFFE6F5C8),
  Color(0xFFD7B8FF),
  Color(0xFFFFB98A),
];

/// Texto sobre los colores del reparto.
const textoReparto = Color(0xFF00332B);

/// Verde claro de los botones elegidos y del disponible.
const limaReparto = Color(0xFFE6F5C8);

/// Coral para lo que falta o se pasa.
const coralReparto = Color(0xFFFF6F59);

/// Color fijo de una categoría de gasto (el mismo en Presupuestos y en Pagos Mensuales).
Color colorDeCategoria(FinanzasStore store, String categoria) {
  final lista = store.categorias(TipoMovimiento.egreso);
  final i = lista.indexOf(categoria);
  // Las que no están en la lista (ej. "Vivienda") toman colores después de las de la lista,
  // para no repetir el de una categoría conocida.
  final n = i >= 0 ? i : lista.length + categoria.codeUnits.fold<int>(0, (s, c) => s + c) % 3;
  return coloresReparto[n % coloresReparto.length];
}

/// Un pedazo de la barra de reparto.
class SegmentoReparto {
  const SegmentoReparto(this.nombre, this.valor, {this.color, this.libre = false});

  final String nombre;
  final double valor;

  /// Relleno del pedazo (null + [libre] = rayado; null sin [libre] = coral).
  final Color? color;

  /// Lo que queda libre: se dibuja rayado con borde verde claro.
  final bool libre;
}

/// Barra grande que reparte un total en pedazos proporcionales, con el nombre y el monto
/// adentro cuando caben y una leyenda debajo para los que no.
class BarraReparto extends StatelessWidget {
  const BarraReparto({
    super.key,
    required this.store,
    required this.segmentos,
    this.factor = 1,
    this.alto = 120,
  });

  final FinanzasStore store;
  final List<SegmentoReparto> segmentos;

  /// Multiplica los montos mostrados (0.5 = por quincena).
  final double factor;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final segs = segmentos.where((s) => s.valor > 0).toList();
    final total = segs.fold<double>(0, (s, x) => s + x.valor);
    final textoHeroe = Paleta.actual.heroeTexto;
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.maxWidth;
        final caben = <bool>[for (final s in segs) total > 0 && s.valor / total * ancho >= 96];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: alto,
                color: textoHeroe.withValues(alpha: 0.08),
                child: Row(
                  children: [
                    for (var i = 0; i < segs.length; i++)
                      Expanded(
                        flex: math.max(1, (segs[i].valor / total * 10000).round()),
                        child: _Pedazo(
                          seg: segs[i],
                          ultimo: i == segs.length - 1,
                          texto: caben[i]
                              ? (segs[i].nombre, visible(store, dinero(segs[i].valor * factor)))
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (caben.contains(false)) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < segs.length; i++)
                    if (!caben[i])
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: segs[i].color ?? (segs[i].libre ? null : coralReparto),
                              borderRadius: BorderRadius.circular(3),
                              border: segs[i].libre
                                  ? Border.all(color: limaReparto, width: 2)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${segs[i].nombre} ${visible(store, dinero(segs[i].valor * factor))}',
                              style: TextStyle(
                                fontSize: 14,
                                color: textoHeroe.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ],
                      ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Pedazo extends StatelessWidget {
  const _Pedazo({required this.seg, required this.ultimo, required this.texto});

  final SegmentoReparto seg;
  final bool ultimo;
  final (String, String)? texto;

  @override
  Widget build(BuildContext context) {
    final heroe = Paleta.actual.heroe;
    final colorTexto = seg.libre || seg.color == null ? Paleta.actual.heroeTexto : textoReparto;
    final contenido = texto == null
        ? null
        : Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    texto!.$1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colorTexto,
                      height: 1.15,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(texto!.$2, style: estiloMonto(14, color: colorTexto)),
                ),
              ],
            ),
          );
    final separador = ultimo ? null : Border(right: BorderSide(color: heroe, width: 2));
    if (seg.libre) {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: limaReparto, width: 2),
          borderRadius: BorderRadius.horizontal(right: Radius.circular(ultimo ? 16 : 0)),
        ),
        child: CustomPaint(
          painter: _Rayas(Paleta.actual.heroeTexto.withValues(alpha: 0.10)),
          child: SizedBox.expand(child: contenido),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(color: seg.color ?? coralReparto, border: separador),
      child: SizedBox.expand(child: contenido),
    );
  }
}

class _Rayas extends CustomPainter {
  const _Rayas(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 8;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (double x = -size.height; x < size.width + size.height; x += 16) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Rayas old) => old.color != color;
}

/// Botones "Mensual / Quincenal" sobre el color del encabezado.
class SelectorPeriodo extends StatelessWidget {
  const SelectorPeriodo({super.key, required this.quincenal, required this.onCambio});

  final bool quincenal;
  final ValueChanged<bool> onCambio;

  @override
  Widget build(BuildContext context) {
    final texto = Paleta.actual.heroeTexto;
    Widget boton(String etiqueta, bool valor) {
      final activo = quincenal == valor;
      return Material(
        color: activo ? limaReparto : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => onCambio(valor),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: activo ? Paleta.actual.heroe : texto,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: texto.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [boton('Mensual', false), boton('Quincenal', true)],
        ),
      ),
    );
  }
}

/// Encabezado grande de color: un título, un monto destacado, la barra de reparto y una fila
/// de cifras.
class HeroeReparto extends StatelessWidget {
  const HeroeReparto({
    super.key,
    required this.store,
    required this.titulo,
    required this.monto,
    required this.segmentos,
    required this.cifras,
    this.negativo = false,
    this.factor = 1,
    this.accion,
  });

  final FinanzasStore store;
  final String titulo;
  final double monto;
  final bool negativo;
  final List<SegmentoReparto> segmentos;
  final List<(String, double)> cifras;
  final double factor;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final texto = Paleta.actual.heroeTexto;
    return CajaInteractiva(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 24),
      color: Paleta.actual.heroe,
      conBorde: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 10,
            children: [
              Text(
                titulo,
                style: TextStyle(fontSize: 16, color: limaReparto, fontWeight: FontWeight.w500),
              ),
              ?accion,
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            // El monto cuenta hasta el nuevo valor (CountNumber de Cashew, GPL-3.0).
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: monto),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutQuint,
              builder: (_, valor, _) => Text(
                visible(store, dinero(valor)),
                style: estiloMonto(
                  52,
                  color: negativo ? coralReparto : texto,
                  peso: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          BarraReparto(store: store, segmentos: segmentos, factor: factor),
          const SizedBox(height: 20),
          Divider(height: 1, color: texto.withValues(alpha: 0.2)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 40,
            runSpacing: 12,
            children: [
              for (final (etiqueta, valor) in cifras)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      etiqueta,
                      style: TextStyle(fontSize: 14, color: texto.withValues(alpha: 0.8)),
                    ),
                    Text(
                      visible(store, dinero(valor)),
                      style: estiloMonto(24, color: texto, peso: FontWeight.w700),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Fila "Categoría · ₡real de ₡plan" con su barra (verde, o coral si se pasa).
class FilaAvance extends StatelessWidget {
  const FilaAvance({
    super.key,
    required this.store,
    required this.nombre,
    required this.real,
    required this.plan,
    this.color,
    this.pasarseEsMalo = true,
  });

  final FinanzasStore store;
  final String nombre;
  final double real;
  final double plan;
  final Color? color;
  final bool pasarseEsMalo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final avance = plan > 0 ? real / plan : (real > 0 ? 1.0 : 0.0);
    final pasado = pasarseEsMalo && real > plan + 0.005;
    final relleno = pasado ? coralReparto : tema.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (color != null) ...[
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(child: Text(nombre, style: tema.textTheme.bodyMedium)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  visible(store, '${dinero(real)} de ${dinero(plan)}'),
                  textAlign: TextAlign.right,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: pasado ? coralReparto : tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: avance.isFinite ? avance.clamp(0.0, 1.0) : 0,
              minHeight: 10,
              color: relleno,
              backgroundColor: tema.colorScheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
    );
  }
}

/// Caja con título, contenido y una fila de total abajo (como las del costado del diseño).
class CajaResumen extends StatelessWidget {
  const CajaResumen({super.key, required this.titulo, required this.children, this.total});

  final String titulo;
  final List<Widget> children;
  final (String, String)? total;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return CajaInteractiva(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          ...children,
          if (total != null) ...[
            const SizedBox(height: 8),
            Divider(height: 1, color: tema.colorScheme.outlineVariant),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    total!.$1,
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  total!.$2,
                  style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
