// Adaptado de Cashew (https://github.com/jameskokoska/Cashew), © James Kokoska y colaboradores.
// Licencia GPL-3.0 (ver LICENSE). Modificado para Finance el 31/12/2026.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../util/tema.dart';
import 'tocable.dart';

/// Tira de meses que se desliza; el elegido queda al centro y subrayado. (MonthSelector de
/// Cashew)
class SelectorMeses extends StatefulWidget {
  const SelectorMeses({
    super.key,
    required this.mes,
    required this.primero,
    required this.ultimo,
    required this.onMes,
  });

  final DateTime mes;
  final DateTime primero;
  final DateTime ultimo;
  final ValueChanged<DateTime> onMes;

  @override
  State<SelectorMeses> createState() => _SelectorMesesState();
}

class _SelectorMesesState extends State<SelectorMeses> {
  static const _anchoMes = 100.0;
  final _scroll = ScrollController();

  static int _n(DateTime f) => f.year * 12 + f.month - 1;

  int get _desde => _n(widget.primero) < _n(widget.mes) ? _n(widget.primero) : _n(widget.mes);
  int get _hasta => _n(widget.ultimo) > _n(widget.mes) ? _n(widget.ultimo) : _n(widget.mes);

  void _centrar({bool animado = true}) {
    if (!_scroll.hasClients) return;
    final destino = (_n(widget.mes) - _desde) * _anchoMes;
    if (animado) {
      _scroll.animateTo(
        destino,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scroll.jumpTo(destino);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centrar(animado: false));
  }

  @override
  void didUpdateWidget(SelectorMeses anterior) {
    super.didUpdateWidget(anterior);
    if (_n(anterior.mes) != _n(widget.mes)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _centrar());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hoy = _n(DateTime.now());
    final elegido = _n(widget.mes);
    final desde = _desde;
    return SizedBox(
      height: 50,
      child: LayoutBuilder(
        builder: (context, c) => ListView.builder(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          // Espacio a los lados para que el primero y el último también lleguen al centro.
          padding: EdgeInsets.symmetric(horizontal: (c.maxWidth - _anchoMes) / 2),
          itemExtent: _anchoMes,
          itemCount: _hasta - desde + 1,
          itemBuilder: (context, i) {
            final n = desde + i;
            final f = DateTime(n ~/ 12, n % 12 + 1);
            final nombre = DateFormat('MMMM', 'es').format(f);
            final activo = n == elegido;
            return Tocable(
              onTap: () => widget.onMes(f),
              child: Column(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 300),
                          style: DefaultTextStyle.of(context).style.copyWith(
                            fontSize: 14,
                            fontWeight: activo || n == hoy ? FontWeight.w700 : FontWeight.w500,
                            color: activo ? Paleta.texto : Paleta.textoSuave,
                          ),
                          child: Text('${nombre[0].toUpperCase()}${nombre.substring(1)}'),
                        ),
                        if (f.year != DateTime.now().year)
                          Text(
                            '${f.year}',
                            style: TextStyle(fontSize: 11, color: Paleta.textoSuave),
                          ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    height: 3,
                    width: activo ? _anchoMes : (n == hoy ? 24 : 0),
                    decoration: BoxDecoration(
                      color: activo ? Paleta.acento : Paleta.borde,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
