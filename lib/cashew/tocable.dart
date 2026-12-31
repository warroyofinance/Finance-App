// Adaptado de Cashew (https://github.com/jameskokoska/Cashew), © James Kokoska y colaboradores.
// Licencia GPL-3.0 (ver LICENSE). Modificado para Finance el 31/12/2026.

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Lo que se toca responde al instante: se aclara mientras está presionado. Mantener presionado
/// (o clic derecho) hace la segunda acción. (Tappable / FadedButton de Cashew)
class Tocable extends StatefulWidget {
  const Tocable({super.key, required this.child, required this.onTap, this.onLongPress});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<Tocable> createState() => _TocableState();
}

class _TocableState extends State<Tocable> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this);
  late final _opacidad = _anim
      .drive(CurveTween(curve: Curves.decelerate))
      .drive(Tween<double>(begin: 1, end: 0.5));

  void _bajar(TapDownDetails _) => _anim.animateTo(
    1,
    duration: const Duration(milliseconds: 150),
    curve: Curves.easeInOutCubicEmphasized,
  );

  void _soltar() =>
      _anim.animateTo(0, duration: const Duration(milliseconds: 230), curve: Curves.easeOutCubic);

  void _segunda() {
    _soltar();
    HapticFeedback.heavyImpact();
    widget.onLongPress!();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final larga = widget.onLongPress;
    return Listener(
      onPointerDown: (e) {
        if (larga != null &&
            e.kind == PointerDeviceKind.mouse &&
            e.buttons == kSecondaryMouseButton) {
          larga();
        }
      },
      child: MouseRegion(
        cursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _bajar,
          onTapUp: (_) => _soltar(),
          onTapCancel: _soltar,
          onTap: widget.onTap,
          onLongPress: larga == null ? null : _segunda,
          child: Semantics(
            button: true,
            child: FadeTransition(opacity: _opacidad, child: widget.child),
          ),
        ),
      ),
    );
  }
}
