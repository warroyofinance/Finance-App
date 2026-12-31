import 'package:flutter/material.dart';

import '../util/tema.dart';

/// Tarjeta de la app: como [Card], pero viva. Al pasar el mouse se levanta un poco, se le
/// marca el borde y gana sombra; al tocarla se hunde apenas. Úsala en lugar de [Card].
class Tarjeta extends StatelessWidget {
  const Tarjeta({super.key, this.child, this.margin, this.color, this.shape, this.clipBehavior});

  final Widget? child;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final ShapeBorder? shape;
  final Clip? clipBehavior;

  @override
  Widget build(BuildContext context) {
    final base = shape ?? Theme.of(context).cardTheme.shape;
    return Interactiva(
      builder: (activa) {
        var forma = base;
        if (activa && forma is RoundedRectangleBorder) {
          forma = forma.copyWith(
            side: forma.side.copyWith(color: Paleta.acento.withValues(alpha: 0.45)),
          );
        }
        return Card(
          margin: margin,
          color: color,
          shape: forma,
          clipBehavior: clipBehavior,
          elevation: activa ? 6 : 0,
          shadowColor: Colors.black.withValues(alpha: 0.35),
          child: child,
        );
      },
    );
  }
}

/// Le da vida a cualquier tarjeta: se levanta al pasar el mouse y se hunde al tocarla.
/// No atrapa los toques: el contenido sigue recibiendo sus clics.
class Interactiva extends StatefulWidget {
  const Interactiva({super.key, required this.builder});

  /// Construye la tarjeta; `activa` es true mientras el mouse está encima.
  final Widget Function(bool activa) builder;

  @override
  State<Interactiva> createState() => _InteractivaState();
}

class _InteractivaState extends State<Interactiva> {
  bool _encima = false;
  bool _presionada = false;

  @override
  Widget build(BuildContext context) {
    const duracion = Duration(milliseconds: 160);
    return MouseRegion(
      onEnter: (_) => setState(() => _encima = true),
      onExit: (_) => setState(() {
        _encima = false;
        _presionada = false;
      }),
      child: Listener(
        onPointerDown: (_) => setState(() => _presionada = true),
        onPointerUp: (_) => setState(() => _presionada = false),
        onPointerCancel: (_) => setState(() => _presionada = false),
        child: AnimatedScale(
          duration: duracion,
          curve: Curves.easeOut,
          scale: _presionada ? 0.985 : 1,
          child: TweenAnimationBuilder<double>(
            duration: duracion,
            curve: Curves.easeOut,
            tween: Tween(end: _encima && !_presionada ? -3 : 0),
            builder: (context, y, hijo) => Transform.translate(offset: Offset(0, y), child: hijo),
            child: widget.builder(_encima),
          ),
        ),
      ),
    );
  }
}

/// Caja con color y borde redondo que también reacciona al mouse y al toque (para tarjetas
/// hechas a mano, como las de Inicio).
class CajaInteractiva extends StatelessWidget {
  const CajaInteractiva({
    super.key,
    required this.child,
    this.padding,
    this.color,
    this.radio = radioTarjeta,
    this.conBorde = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final double radio;
  final bool conBorde;

  @override
  Widget build(BuildContext context) {
    return Interactiva(
      builder: (activa) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? Paleta.tarjeta,
          borderRadius: BorderRadius.circular(radio),
          border: conBorde
              ? Border.all(color: activa ? Paleta.acento.withValues(alpha: 0.45) : Paleta.borde)
              : null,
          boxShadow: activa
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
              : const [],
        ),
        child: child,
      ),
    );
  }
}
