import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

enum Moneda {
  colones('₡', 'Colones (₡)', 'CRC'),
  dolares(r'$', r'Dólares ($)', 'USD');

  const Moneda(this.simbolo, this.nombre, this.codigo);

  final String simbolo;
  final String nombre;
  final String codigo;

  static Moneda? desdeCodigo(String? codigo) => values.where((m) => m.codigo == codigo).firstOrNull;

  /// La otra moneda (para registrar pagos en dólares cuando la principal es colones, y viceversa).
  Moneda get otra => this == colones ? dolares : colones;
}

/// Moneda con la que se muestran todos los montos (se cambia en Configuración).
Moneda monedaActual = Moneda.colones;

/// Monto en una moneda específica (ej. $2.99 aunque la principal sea colones).
String dineroEn(double monto, Moneda moneda) {
  final texto = '${moneda.simbolo}${_miles.format(monto.abs())}';
  return monto < 0 ? '-$texto' : texto;
}

// Miles con coma y decimales con punto: 1,234,567.50
final _miles = NumberFormat('#,##0.00', 'en_US');
final _milesEditable = NumberFormat('#,##0.##', 'en_US');

/// Monto con símbolo, miles con coma y dos decimales con punto: ₡1,234,567.50
String dinero(double monto) {
  final texto = '${monedaActual.simbolo}${_miles.format(monto.abs())}';
  return monto < 0 ? '-$texto' : texto;
}

/// Texto inicial de un campo de monto: 1,234,567 o 1,234.5 (sin símbolo).
String montoEditable(double monto) => _milesEditable.format(monto);

/// Convierte el texto de un campo de monto ("12,500.50") a número.
double? leerMonto(String? texto) => double.tryParse((texto ?? '').replaceAll(',', '').trim());

/// Mientras se escribe un monto: agrega las comas de miles, un solo punto decimal
/// y máximo dos decimales. Mantiene el cursor en su lugar.
class FormateadorMiles extends TextInputFormatter {
  const FormateadorMiles({this.permiteNegativo = false});

  final bool permiteNegativo;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue anterior, TextEditingValue nuevo) {
    final crudo = nuevo.text;
    // Cuántos caracteres "significativos" (dígitos, punto, signo) hay antes del cursor.
    final cursor = nuevo.selection.baseOffset.clamp(0, crudo.length);
    int significativos(String s) => s.replaceAll(RegExp(r'[^0-9.\-]'), '').length;
    final antesDelCursor = significativos(crudo.substring(0, cursor));

    var limpio = crudo.replaceAll(RegExp(permiteNegativo ? r'[^0-9.\-]' : r'[^0-9.]'), '');
    final negativo = permiteNegativo && limpio.startsWith('-');
    limpio = limpio.replaceAll('-', '');
    final punto = limpio.indexOf('.');
    var entero = punto < 0 ? limpio : limpio.substring(0, punto);
    var decimales = punto < 0 ? null : limpio.substring(punto + 1).replaceAll('.', '');
    if (decimales != null && decimales.length > 2) decimales = decimales.substring(0, 2);
    entero = entero.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    final conMiles = entero.isEmpty ? '' : NumberFormat('#,##0', 'en_US').format(int.parse(entero));
    final texto = '${negativo ? '-' : ''}$conMiles${decimales == null ? '' : '.$decimales'}';

    // Reubicar el cursor después del mismo número de caracteres significativos.
    var posicion = 0, vistos = 0;
    while (posicion < texto.length && vistos < antesDelCursor) {
      if (RegExp(r'[0-9.\-]').hasMatch(texto[posicion])) vistos++;
      posicion++;
    }
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: posicion),
    );
  }
}

String nombreMes(DateTime mes) {
  final texto = DateFormat.yMMMM('es').format(mes);
  return texto[0].toUpperCase() + texto.substring(1);
}

String mesCorto(DateTime mes) => DateFormat('MMM', 'es').format(mes).replaceAll('.', '');

String fechaCorta(DateTime fecha) => DateFormat('d MMM', 'es').format(fecha);

String fechaLarga(DateTime fecha) => DateFormat("d 'de' MMMM 'de' y", 'es').format(fecha);

/// Días desde hoy hasta [fecha] (negativo si ya pasó).
int diasHasta(DateTime fecha) {
  final hoy = DateTime.now();
  return DateTime(
    fecha.year,
    fecha.month,
    fecha.day,
  ).difference(DateTime(hoy.year, hoy.month, hoy.day)).inDays;
}
