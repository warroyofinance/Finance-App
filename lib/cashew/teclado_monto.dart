// Adaptado de Cashew (https://github.com/jameskokoska/Cashew), © James Kokoska y colaboradores.
// Licencia GPL-3.0 (ver LICENSE). Modificado para Finance el 31/12/2026.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../util/formato.dart';
import '../util/tema.dart';
import 'ventanas.dart';

/// Resultado de "1500+250×2" (× y ÷ primero); null si no se puede calcular. Un operador
/// suelto al final no cuenta.
double? calcular(String cuenta) {
  final limpia = cuenta.replaceAll(',', '').replaceAll(RegExp(r'[+\-×÷]+$'), '');
  final partes = RegExp(r'\d+\.?\d*|\.\d+|[+\-×÷]').allMatches(limpia).map((m) => m[0]!).toList();
  if (partes.isEmpty || partes.length.isEven) return null;
  final sumandos = <double>[];
  var signo = 1.0;
  for (var i = 0; i < partes.length; i += 2) {
    final n = double.tryParse(partes[i]);
    if (n == null) return null;
    switch (i == 0 ? '+' : partes[i - 1]) {
      case '+':
        signo = 1;
        sumandos.add(n);
      case '-':
        signo = -1;
        sumandos.add(signo * n);
      case '×':
        sumandos.last *= n;
      case '÷':
        if (n == 0) return null;
        sumandos.last /= n;
      default:
        return null;
    }
  }
  final total = sumandos.fold<double>(0, (s, v) => s + v);
  return (total * 100).round() / 100;
}

/// Abre el teclado con calculadora; devuelve el monto o null si se cerró.
Future<double?> pedirMonto(BuildContext context, {double? inicial, String? simbolo}) =>
    abrirFormulario<double>(
      context: context,
      builder: (_) => TecladoMonto(inicial: inicial, simbolo: simbolo ?? monedaActual.simbolo),
    );

/// Teclado de montos con calculadora. (SelectAmount / NumberPadAmount de Cashew)
class TecladoMonto extends StatefulWidget {
  const TecladoMonto({super.key, this.inicial, required this.simbolo});

  final double? inicial;
  final String simbolo;

  @override
  State<TecladoMonto> createState() => _TecladoMontoState();
}

class _TecladoMontoState extends State<TecladoMonto> {
  late String _cuenta = (widget.inicial ?? 0) > 0
      ? widget.inicial!.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '')
      : '';

  static const _operadores = '+-×÷';

  bool get _esCuenta => _cuenta.split('').any(_operadores.contains);

  void _agregar(String t) {
    HapticFeedback.selectionClick();
    setState(() {
      final ultimo = _cuenta.isEmpty ? '' : _cuenta[_cuenta.length - 1];
      if (_operadores.contains(t)) {
        if (_cuenta.isEmpty) return;
        if (_operadores.contains(ultimo)) _cuenta = _cuenta.substring(0, _cuenta.length - 1);
        _cuenta += t;
        return;
      }
      final numero = _cuenta.split(RegExp(r'[+\-×÷]')).last;
      if (t == '.') {
        if (numero.contains('.')) return;
        _cuenta += numero.isEmpty ? '0.' : '.';
        return;
      }
      if (numero.contains('.') && numero.split('.').last.length >= 2) return;
      if (numero.length >= 12) return;
      if (numero == '0') _cuenta = _cuenta.substring(0, _cuenta.length - 1);
      _cuenta += t;
    });
  }

  void _borrar() => setState(() {
    if (_cuenta.isNotEmpty) _cuenta = _cuenta.substring(0, _cuenta.length - 1);
  });

  void _listo() {
    final n = calcular(_cuenta);
    if (n != null && n > 0) Navigator.pop(context, n);
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.enter ||
        e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _listo();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _borrar();
      return KeyEventResult.handled;
    }
    final t = switch (e.character) {
      '*' => '×',
      '/' => '÷',
      ',' => '.',
      final c => c,
    };
    if (t != null && RegExp(r'^[0-9.+\-×÷]$').hasMatch(t)) {
      _agregar(t);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// "1500+250" → "1,500 + 250".
  String get _cuentaVisible => _cuenta
      .replaceAllMapped(RegExp(r'\d+(?=\.|\D|$)'), (m) {
        final antes = m.start > 0 ? m.input[m.start - 1] : '';
        if (antes == '.') return m[0]!;
        return m[0]!.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
      })
      .replaceAllMapped(RegExp(r'[+\-×÷]'), (m) => ' ${m[0]} ');

  Widget _boton(String t, {VoidCallback? accion, VoidCallback? larga, bool operador = false}) {
    final c = Paleta.actual;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: operador ? c.acentoSuave : c.suave,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: accion ?? () => _agregar(t),
            onLongPress: larga,
            child: SizedBox(
              height: 56,
              child: Center(
                child: t == '<'
                    ? Icon(
                        Icons.backspace_outlined,
                        size: 22,
                        color: c.texto,
                        semanticLabel: 'Borrar',
                      )
                    : Text(t, style: estiloMonto(24, color: operador ? c.enlace : c.texto)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = calcular(_cuenta);
    final contenido = Focus(
      autofocus: true,
      onKeyEvent: _tecla,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 26,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  _esCuenta ? _cuentaVisible : '',
                  style: estiloMonto(18, color: Paleta.textoSuave),
                ),
              ),
            ),
            SizedBox(
              height: 60,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  _esCuenta || _cuenta.isEmpty
                      ? '${widget.simbolo}${montoEditable(n ?? 0)}'
                      : '${widget.simbolo}$_cuentaVisible',
                  style: estiloMonto(44, color: Paleta.texto, peso: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final fila in const [
              ['1', '2', '3', '÷'],
              ['4', '5', '6', '×'],
              ['7', '8', '9', '-'],
              ['.', '0', '<', '+'],
            ])
              Row(
                children: [
                  for (final t in fila)
                    t == '<'
                        ? _boton(t, accion: _borrar, larga: () => setState(() => _cuenta = ''))
                        : _boton(t, operador: _operadores.contains(t)),
                ],
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: n != null && n > 0 ? _listo : null, child: const Text('Listo')),
          ],
        ),
      ),
    );
    if (DentroDeHoja.de(context)) return contenido;
    return Dialog(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 380), child: contenido),
    );
  }
}
