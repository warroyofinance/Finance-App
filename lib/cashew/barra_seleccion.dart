// Adaptado de Cashew (https://github.com/jameskokoska/Cashew), © James Kokoska y colaboradores.
// Licencia GPL-3.0 (ver LICENSE). Modificado para Finance el 31/12/2026.

import 'package:flutter/material.dart';

import '../util/tema.dart';

/// Barra que baja cuando hay movimientos seleccionados: cuántos, cuánto suman y qué hacer con
/// ellos. (SelectedTransactionsAppBar de Cashew)
class BarraSeleccion extends StatelessWidget {
  const BarraSeleccion({
    super.key,
    required this.cantidad,
    required this.total,
    required this.onCerrar,
    required this.onTodos,
    required this.onEliminar,
  });

  final int cantidad;
  final String total;
  final VoidCallback onCerrar;
  final VoidCallback onTodos;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.bottomCenter,
      child: cantidad == 0
          ? const SizedBox(width: double.infinity)
          : Material(
              color: c.acentoSuave,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Quitar selección',
                      onPressed: onCerrar,
                      icon: const Icon(Icons.close),
                    ),
                    Text('$cantidad', style: estiloMonto(18, color: c.texto)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          total,
                          style: estiloMonto(18, color: c.texto, peso: FontWeight.w700),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Seleccionar todos',
                      onPressed: onTodos,
                      icon: const Icon(Icons.select_all),
                    ),
                    IconButton(
                      tooltip: 'Eliminar seleccionados',
                      onPressed: onEliminar,
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
