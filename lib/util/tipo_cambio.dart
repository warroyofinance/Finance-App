import 'dart:convert';

import 'package:http/http.dart' as http;

/// Tipo de cambio del dólar (colones por dólar).
class TipoCambio {
  const TipoCambio({
    required this.compra,
    required this.venta,
    required this.fecha,
    this.manual = false,
  });

  final double compra;

  /// El que se usa para convertir pagos en dólares (lo que cobra el banco).
  final double venta;
  final DateTime fecha;

  /// Lo escribió la persona (no se reemplaza al actualizar automáticamente).
  final bool manual;

  Map<String, dynamic> toJson() => {
    'compra': compra,
    'venta': venta,
    'fecha': fecha.toIso8601String(),
    'manual': manual,
  };

  factory TipoCambio.fromJson(Map<String, dynamic> j) => TipoCambio(
    compra: (j['compra'] as num).toDouble(),
    venta: (j['venta'] as num).toDouble(),
    fecha: DateTime.parse(j['fecha'] as String),
    manual: (j['manual'] as bool?) ?? false,
  );
}

/// Tipo de cambio de referencia del Banco Central de Costa Rica, publicado por el
/// Ministerio de Hacienda (servicio público, sin clave). Devuelve null si no hay internet.
Future<TipoCambio?> consultarTipoCambioBCCR() async {
  try {
    final respuesta = await http
        .get(Uri.parse('https://api.hacienda.go.cr/indicadores/tc/dolar'))
        .timeout(const Duration(seconds: 15));
    if (respuesta.statusCode != 200) return null;
    final json = jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;
    final venta = json['venta'] as Map<String, dynamic>;
    final compra = json['compra'] as Map<String, dynamic>;
    return TipoCambio(
      compra: (compra['valor'] as num).toDouble(),
      venta: (venta['valor'] as num).toDouble(),
      fecha: DateTime.parse(venta['fecha'] as String),
    );
  } catch (_) {
    return null;
  }
}
