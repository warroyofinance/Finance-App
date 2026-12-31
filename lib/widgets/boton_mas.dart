import 'package:flutter/material.dart';

/// Botón redondo "+" abajo a la derecha (como en Inicio) para agregar lo de cada página.
class ConBotonMas extends StatelessWidget {
  const ConBotonMas({
    super.key,
    required this.child,
    required this.tooltip,
    required this.onPressed,
  });

  final Widget child;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          right: 24,
          bottom: 24,
          child: FloatingActionButton(
            // Varias páginas con botón pueden convivir (pestañas): sin animación compartida.
            heroTag: null,
            tooltip: tooltip,
            shape: const CircleBorder(),
            onPressed: onPressed,
            child: const Icon(Icons.add, size: 30),
          ),
        ),
      ],
    );
  }
}

/// Espacio al final de las listas para que el botón "+" no tape lo último.
const espacioBotonMas = 96.0;
