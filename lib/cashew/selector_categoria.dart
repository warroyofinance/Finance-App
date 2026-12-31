// Adaptado de Cashew (https://github.com/jameskokoska/Cashew), © James Kokoska y colaboradores.
// Licencia GPL-3.0 (ver LICENSE). Modificado para Finance el 31/12/2026.

import 'package:flutter/material.dart';

import '../data/finanzas_store.dart';
import '../util/tema.dart';
import '../widgets/reparto.dart' show colorDeCategoria, textoReparto;
import 'tocable.dart';

/// Ícono de una categoría según su nombre.
IconData iconoDeCategoria(String categoria) {
  final n = categoria.toLowerCase();
  bool es(List<String> claves) => claves.any(n.contains);
  if (es(['diferencial'])) return Icons.currency_exchange;
  if (es(['comida', 'super', 'restaur', 'aliment'])) return Icons.restaurant;
  if (es(['transport', 'carro', 'moto', 'gasolina', 'viaje'])) return Icons.directions_bus_outlined;
  if (es(['servicio', 'internet', 'luz', 'agua'])) return Icons.bolt_outlined;
  if (es(['ropa', 'zapat'])) return Icons.checkroom;
  if (es(['compra'])) return Icons.shopping_bag_outlined;
  if (es(['cuidado', 'salud', 'médic', 'medic'])) return Icons.spa_outlined;
  if (es(['higiene', 'aseo'])) return Icons.soap_outlined;
  if (es(['hogar', 'vivienda', 'casa', 'alquiler'])) return Icons.home_outlined;
  if (es(['estudio', 'educa', 'univers', 'curso'])) return Icons.school_outlined;
  if (es(['salario', 'sueldo', 'trabajo'])) return Icons.work_outline;
  if (es(['regalo'])) return Icons.card_giftcard;
  if (es(['entreten', 'ocio', 'juego'])) return Icons.sports_esports_outlined;
  if (es(['deuda', 'crédito', 'credito', 'préstamo', 'prestamo'])) return Icons.credit_card;
  if (es(['ahorro', 'interes', 'interés'])) return Icons.savings_outlined;
  if (es(['ingreso'])) return Icons.south_west;
  return Icons.category_outlined;
}

/// Categorías como círculos con ícono y color: en el teléfono se deslizan, en la computadora se
/// ven todas. (SelectCategory de Cashew)
class SelectorCategoria extends StatefulWidget {
  const SelectorCategoria({
    super.key,
    required this.store,
    required this.categorias,
    required this.elegida,
    required this.onElegir,
  });

  final FinanzasStore store;
  final List<String> categorias;
  final String elegida;
  final ValueChanged<String> onElegir;

  @override
  State<SelectorCategoria> createState() => _SelectorCategoriaState();
}

class _SelectorCategoriaState extends State<SelectorCategoria> {
  final _activa = GlobalKey();

  @override
  void initState() {
    super.initState();
    // La elegida (o sugerida) queda a la vista aunque esté al final de la fila.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _activa.currentContext;
      if (ctx == null || !ctx.mounted) return;
      final fila = Scrollable.maybeOf(ctx, axis: Axis.horizontal);
      final caja = ctx.findRenderObject();
      if (fila != null && caja != null) fila.position.ensureVisible(caja, alignment: 0.5);
    });
  }

  Widget _opcion(String cat) {
    final activa = cat == widget.elegida;
    final color = colorDeCategoria(widget.store, cat);
    return Tocable(
      key: activa ? _activa : ValueKey(cat),
      onTap: () => widget.onElegir(cat),
      child: Semantics(
        selected: activa,
        child: SizedBox(
          width: 84,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: activa ? Paleta.acento : Colors.transparent,
                    width: 3,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: Icon(iconoDeCategoria(cat), color: textoReparto, size: 24),
              ),
              const SizedBox(height: 7),
              Text(
                cat,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.15,
                  fontWeight: activa ? FontWeight.w700 : FontWeight.w500,
                  color: activa ? Paleta.texto : Paleta.textoSuave,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final opciones = [for (final c in widget.categorias) _opcion(c)];
    if (MediaQuery.sizeOf(context).width >= 720) {
      return Wrap(spacing: 2, runSpacing: 12, children: opciones);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: opciones),
    );
  }
}
