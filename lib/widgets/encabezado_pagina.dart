import 'package:flutter/material.dart';

import '../cashew/selector_meses.dart';
import '../data/finanzas_store.dart';
import '../util/formato.dart';
import '../util/texto.dart';

/// Título de la página, selector de mes opcional (compartido entre páginas) y acciones.
class EncabezadoPagina extends StatelessWidget {
  const EncabezadoPagina({
    super.key,
    required this.titulo,
    required this.store,
    this.subtitulo,
    this.conMes = true,
    this.accion,
    this.alVolver,
  });

  final String titulo;
  final String? subtitulo;
  final FinanzasStore store;
  final bool conMes;
  final Widget? accion;

  /// Si se indica, muestra una flecha para volver (páginas de detalle).
  final VoidCallback? alVolver;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final selectorMes = Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tema.dividerTheme.color ?? tema.dividerColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Mes anterior',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => store.cambiarMes(-1),
          ),
          SizedBox(
            width: 140,
            child: Text(
              nombreMes(store.mes),
              textAlign: TextAlign.center,
              style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Mes siguiente',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => store.cambiarMes(1),
          ),
        ],
      ),
    );

    final titulos = Row(
      children: [
        if (alVolver != null) ...[
          IconButton.outlined(
            tooltip: 'Volver',
            onPressed: alVolver,
            icon: const Icon(Icons.arrow_back),
          ),
          const SizedBox(width: 12),
        ],
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                enTitulo(titulo),
                style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
    final telefono = MediaQuery.sizeOf(context).width < 600;
    final acciones = (conMes && !telefono) || accion != null
        ? Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [?accion, if (conMes && !telefono) selectorMes],
          )
        : null;

    // Título a la izquierda y acciones a la derecha; en pantallas angostas, una debajo de la otra.
    final cabeza = Padding(
      padding: EdgeInsets.fromLTRB(telefono ? 16 : 24, telefono ? 12 : 20, telefono ? 16 : 24, 12),
      child: LayoutBuilder(
        builder: (context, c) {
          if (acciones == null) return titulos;
          if (c.maxWidth >= 760) {
            return Row(
              children: [
                Expanded(child: titulos),
                const SizedBox(width: 16),
                acciones,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [titulos, const SizedBox(height: 12), acciones],
          );
        },
      ),
    );
    if (!conMes || !telefono) return cabeza;
    // Teléfono: tira de meses que se desliza, de lado a lado.
    final hoy = DateTime.now();
    final fechas = store.todos.map((m) => m.fecha);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        cabeza,
        SelectorMeses(
          mes: store.mes,
          primero: fechas.fold(hoy, (a, b) => b.isBefore(a) ? b : a),
          ultimo: DateTime(hoy.year, hoy.month + 12),
          onMes: store.irAMes,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
