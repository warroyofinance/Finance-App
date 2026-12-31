import '../models/movimiento.dart';
import 'formato.dart';
import 'importar.dart' show leerMontoBanco;

/// Movimiento que llega desde un atajo del iPhone (ej. la automatización de Apple Pay):
/// `?registrar=gasto&monto=₡4.500,00&comercio=Walmart&tarjeta=BAC Visa`.
/// Se abre el formulario ya lleno para revisarlo (nada se registra solo).
class RegistroRapido {
  const RegistroRapido({
    required this.tipo,
    this.monto,
    this.moneda,
    this.comercio = '',
    this.tarjeta = '',
  });

  final TipoMovimiento tipo;
  final double? monto;

  /// Null = la moneda principal.
  final Moneda? moneda;
  final String comercio;
  final String tarjeta;
}

/// El registro que espera a que se abra el panel (después de iniciar sesión).
RegistroRapido? registroPendiente;

/// Lee los parámetros del enlace; null si no es un registro rápido.
RegistroRapido? leerRegistroRapido(Map<String, String> p) {
  final r = p['registrar']?.toLowerCase();
  if (r == null) return null;
  final textoMonto = (p['monto'] ?? '').trim();
  final enDolares = textoMonto.contains(r'$') || textoMonto.toUpperCase().contains('USD');
  return RegistroRapido(
    tipo: r == 'ingreso' ? TipoMovimiento.ingreso : TipoMovimiento.egreso,
    monto: leerMontoAtajo(textoMonto, dolares: enDolares),
    moneda: enDolares ? Moneda.dolares : null,
    comercio: (p['comercio'] ?? '').trim(),
    tarjeta: (p['tarjeta'] ?? '').trim(),
  );
}

/// Monto como lo da el iPhone: "₡4.500,00", "CRC 4,500.00", "$12.99", "4500".
/// En colones "4.500" son cuatro mil quinientos (punto de miles), no 4.5.
double? leerMontoAtajo(String texto, {required bool dolares}) {
  final t = texto.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (!dolares && RegExp(r'^\d{1,3}\.\d{3}$').hasMatch(t)) {
    return double.tryParse(t.replaceAll('.', ''));
  }
  final n = leerMontoBanco(texto);
  return n?.abs();
}
