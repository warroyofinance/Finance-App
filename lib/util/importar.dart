import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Lectura de estados de cuenta del banco (CSV o Excel .xlsx) para Carga de datos.
///
/// Todo se convierte a una tabla de textos; después el usuario indica qué columna es la
/// fecha, la descripción y el monto (o débito/crédito), y eso se guarda como perfil.

/// Lee un archivo según su extensión. Lanza [FormatException] si no se puede leer.
List<List<String>> leerTabla(Uint8List bytes, String nombreArchivo) {
  final n = nombreArchivo.toLowerCase();
  if (n.endsWith('.xlsx')) return leerXlsx(bytes);
  if (n.endsWith('.xls')) {
    throw const FormatException(
      'Los .xls viejos no se pueden leer. Abrilo en Excel y guardalo como .xlsx o .csv.',
    );
  }
  return leerCsv(_decodificar(bytes));
}

/// UTF-8 (con o sin BOM); si no es válido, Latin-1 (muchos bancos exportan así).
String _decodificar(Uint8List bytes) {
  var b = bytes;
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) b = b.sublist(3);
  try {
    return utf8.decode(b);
  } on FormatException {
    return latin1.decode(b);
  }
}

/// CSV con separador detectado (coma, punto y coma o tabulación) y comillas.
List<List<String>> leerCsv(String texto) {
  final lineas = const LineSplitter().convert(texto).where((l) => l.trim().isNotEmpty).take(20);
  int cuenta(String sep) => lineas.fold(0, (s, l) => s + sep.allMatches(l).length);
  final separador = [';', '\t', ','].reduce((a, b) => cuenta(a) >= cuenta(b) ? a : b);

  final filas = <List<String>>[];
  var fila = <String>[];
  final celda = StringBuffer();
  var enComillas = false;
  for (var i = 0; i < texto.length; i++) {
    final ch = texto[i];
    if (enComillas) {
      if (ch == '"') {
        if (i + 1 < texto.length && texto[i + 1] == '"') {
          celda.write('"');
          i++;
        } else {
          enComillas = false;
        }
      } else {
        celda.write(ch);
      }
    } else if (ch == '"') {
      enComillas = true;
    } else if (ch == separador) {
      fila.add(celda.toString().trim());
      celda.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < texto.length && texto[i + 1] == '\n') i++;
      fila.add(celda.toString().trim());
      celda.clear();
      if (fila.any((c) => c.isNotEmpty)) filas.add(fila);
      fila = <String>[];
    } else {
      celda.write(ch);
    }
  }
  fila.add(celda.toString().trim());
  if (fila.any((c) => c.isNotEmpty)) filas.add(fila);
  return filas;
}

/// Primera hoja de un .xlsx (es un zip con XML). Las fechas de Excel quedan como número de
/// serie; [leerFecha] las entiende.
List<List<String>> leerXlsx(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('El archivo de Excel está dañado o no es .xlsx.');
  }
  String? leer(String ruta) {
    final f = zip.findFile(ruta);
    return f == null ? null : utf8.decode(f.content);
  }

  final compartidos = <String>[];
  final sst = leer('xl/sharedStrings.xml');
  if (sst != null) {
    for (final si in XmlDocument.parse(sst).findAllElements('si')) {
      compartidos.add(si.findAllElements('t').map((t) => t.innerText).join());
    }
  }

  // Ruta de la primera hoja según el libro (por si no se llama sheet1.xml).
  var rutaHoja = 'xl/worksheets/sheet1.xml';
  final libro = leer('xl/workbook.xml');
  final rels = leer('xl/_rels/workbook.xml.rels');
  if (libro != null && rels != null) {
    final hoja = XmlDocument.parse(libro).findAllElements('sheet').firstOrNull;
    final rid = hoja?.attributes
        .where((a) => a.name.local == 'id' && a.name.prefix == 'r')
        .firstOrNull
        ?.value;
    final destino = XmlDocument.parse(rels)
        .findAllElements('Relationship')
        .where((r) => r.getAttribute('Id') == rid)
        .firstOrNull
        ?.getAttribute('Target');
    if (destino != null) {
      rutaHoja = destino.startsWith('/') ? destino.substring(1) : 'xl/$destino';
    }
  }
  final xml =
      leer(rutaHoja) ??
      zip.files
          .where((f) => f.name.startsWith('xl/worksheets/') && f.name.endsWith('.xml'))
          .map((f) => utf8.decode(f.content))
          .firstOrNull;
  if (xml == null) throw const FormatException('El Excel no tiene hojas.');

  final filas = <List<String>>[];
  for (final row in XmlDocument.parse(xml).findAllElements('row')) {
    final fila = <String>[];
    for (final c in row.findElements('c')) {
      final ref = c.getAttribute('r') ?? '';
      final col = _columnaDeRef(ref) ?? fila.length;
      while (fila.length < col) {
        fila.add('');
      }
      final tipo = c.getAttribute('t');
      final v = c.getElement('v')?.innerText ?? '';
      final valor = switch (tipo) {
        's' => compartidos.elementAtOrNull(int.tryParse(v) ?? -1) ?? '',
        'inlineStr' => c.findAllElements('t').map((t) => t.innerText).join(),
        'b' => v == '1' ? 'VERDADERO' : 'FALSO',
        _ => v,
      };
      fila.add(valor.trim());
    }
    if (fila.any((c) => c.isNotEmpty)) filas.add(fila);
  }
  return filas;
}

/// "C12" → 2.
int? _columnaDeRef(String ref) {
  final letras = RegExp(r'^[A-Z]+').stringMatch(ref.toUpperCase());
  if (letras == null) return null;
  var n = 0;
  for (final ch in letras.codeUnits) {
    n = n * 26 + (ch - 64);
  }
  return n - 1;
}

/// Nombre de columna al estilo Excel: 0 → A, 27 → AB.
String letraColumna(int i) {
  var n = i + 1;
  var s = '';
  while (n > 0) {
    final r = (n - 1) % 26;
    s = String.fromCharCode(65 + r) + s;
    n = (n - 1) ~/ 26;
  }
  return s;
}

const _meses = {
  'ene': 1, 'jan': 1, 'feb': 2, 'mar': 3, 'abr': 4, 'apr': 4, 'may': 5, 'jun': 6, //
  'jul': 7, 'ago': 8, 'aug': 8, 'set': 9, 'sep': 9, 'oct': 10, 'nov': 11, 'dic': 12, 'dec': 12,
};

/// Fecha en los formatos que usan los bancos: 30/09/2026, 30-09-26, 2026-09-30,
/// 30 SEP 2026, 30-sep-2026, con o sin hora, o el número de serie de Excel (46295).
/// Con día y mes ambiguos se asume día/mes (como en Costa Rica).
DateTime? leerFecha(String texto) {
  final t = texto.trim().toLowerCase();
  if (t.isEmpty) return null;

  final serie = double.tryParse(t);
  if (serie != null) {
    if (serie < 20000 || serie > 80000) return null;
    final d = DateTime(1899, 12, 30).add(Duration(days: serie.floor()));
    return DateTime(d.year, d.month, d.day);
  }

  int anio(String a) {
    final n = int.parse(a);
    return n < 100 ? 2000 + n : n;
  }

  DateTime? valida(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final f = DateTime(y, m, d);
    return f.month == m ? f : null;
  }

  var m = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(t);
  if (m != null) return valida(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));

  m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})').firstMatch(t);
  if (m != null) {
    final a = int.parse(m[1]!);
    final b = int.parse(m[2]!);
    // Si el segundo no puede ser mes (ej. 09/30/2026), es mes/día.
    return b > 12 && a <= 12 ? valida(anio(m[3]!), a, b) : valida(anio(m[3]!), b, a);
  }

  m = RegExp(r'^(\d{1,2})[\s\-/.]+([a-záéíóú]{3})[a-záéíóú]*\.?[\s\-/.,]+(\d{2,4})').firstMatch(t);
  if (m != null) {
    final mes = _meses[m[2]!.substring(0, 3)];
    if (mes != null) return valida(anio(m[3]!), mes, int.parse(m[1]!));
  }
  return null;
}

/// Monto como lo escriben los bancos: "₡1,234,567.89", "1.234.567,89", "-5,000.00",
/// "(5,000.00)", "5,000.00-", "USD 12.50". Null si no hay número.
double? leerMontoBanco(String texto) {
  var t = texto.trim();
  if (t.isEmpty) return null;
  var negativo = false;
  if (t.startsWith('(') && t.endsWith(')')) {
    negativo = true;
    t = t.substring(1, t.length - 1);
  }
  t = t.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (t.endsWith('-')) {
    negativo = true;
    t = t.substring(0, t.length - 1);
  }
  if (t.startsWith('-')) {
    negativo = !negativo;
    t = t.substring(1);
  }
  if (t.isEmpty || !RegExp(r'\d').hasMatch(t)) return null;

  final coma = t.lastIndexOf(',');
  final punto = t.lastIndexOf('.');
  String normal;
  if (coma >= 0 && punto >= 0) {
    // El último separador es el decimal.
    normal = coma > punto ? t.replaceAll('.', '').replaceAll(',', '.') : t.replaceAll(',', '');
  } else if (coma >= 0) {
    // Solo comas: miles si todas separan grupos de 3 ("1,234,567"); si no, decimal.
    normal = RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(t)
        ? t.replaceAll(',', '')
        : t.replaceAll(',', '.');
  } else if (punto >= 0 && RegExp(r'^\d{1,3}(\.\d{3}){2,}$').hasMatch(t)) {
    normal = t.replaceAll('.', ''); // "1.234.567"
  } else {
    normal = t;
  }
  final n = double.tryParse(normal);
  if (n == null) return null;
  return negativo ? -n : n;
}

/// Cómo leer las columnas de un estado de cuenta. Se guarda con un nombre (ej. "BCR") y se
/// aplica solo cuando otro archivo tiene los mismos encabezados.
class PerfilImportacion {
  PerfilImportacion({
    required this.nombre,
    required this.encabezados,
    required this.filaEncabezado,
    required this.colFecha,
    required this.colDescripcion,
    this.colMonto,
    this.colDebito,
    this.colCredito,
    this.colCategoria,
    this.positivosSonGasto = false,
    this.cuentaId,
  });

  final String nombre;

  /// Encabezados del archivo (en minúscula) para reconocerlo la próxima vez.
  final List<String> encabezados;

  /// Número de fila (desde 0) donde están los encabezados.
  final int filaEncabezado;
  final int colFecha;
  final int colDescripcion;

  /// Una sola columna de monto (negativo = gasto, salvo [positivosSonGasto]).
  final int? colMonto;

  /// O dos columnas: débitos (gastos) y créditos (ingresos).
  final int? colDebito;
  final int? colCredito;

  /// Columna con la categoría (las apps de gastos suelen traerla). Opcional.
  final int? colCategoria;
  final bool positivosSonGasto;

  /// Cuenta de la app a la que se asignan los movimientos.
  final String? cuentaId;

  bool reconoce(List<String> otrosEncabezados) {
    final a = encabezados.where((e) => e.isNotEmpty).toList();
    if (a.isEmpty) return false;
    final b = otrosEncabezados.map((e) => e.trim().toLowerCase()).toList();
    return a.length == b.where((e) => e.isNotEmpty).length && a.every(b.contains);
  }

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'encabezados': encabezados,
    'filaEncabezado': filaEncabezado,
    'colFecha': colFecha,
    'colDescripcion': colDescripcion,
    'colMonto': colMonto,
    'colDebito': colDebito,
    'colCredito': colCredito,
    'colCategoria': colCategoria,
    'positivosSonGasto': positivosSonGasto,
    'cuentaId': cuentaId,
  };

  factory PerfilImportacion.fromJson(Map<String, dynamic> j) => PerfilImportacion(
    nombre: j['nombre'] as String,
    encabezados: ((j['encabezados'] as List<dynamic>?) ?? const []).cast<String>(),
    filaEncabezado: (j['filaEncabezado'] as int?) ?? 0,
    colFecha: j['colFecha'] as int,
    colDescripcion: j['colDescripcion'] as int,
    colMonto: j['colMonto'] as int?,
    colDebito: j['colDebito'] as int?,
    colCredito: j['colCredito'] as int?,
    colCategoria: j['colCategoria'] as int?,
    positivosSonGasto: (j['positivosSonGasto'] as bool?) ?? false,
    cuentaId: j['cuentaId'] as String?,
  );
}

enum TipoFuente {
  banco('Banco'),
  aplicacion('Aplicación de gastos');

  const TipoFuente(this.nombre);

  final String nombre;
}

enum FormatoArchivo {
  csv('CSV', ['csv', 'txt']),
  excel('Excel (.xlsx)', ['xlsx', 'xls']);

  const FormatoArchivo(this.nombre, this.extensiones);

  final String nombre;
  final List<String> extensiones;
}

/// Un banco o una aplicación de gastos de donde se cargan archivos (Configuración →
/// Bancos y aplicaciones). Las columnas se configuran la primera vez que se carga un
/// archivo y quedan guardadas para las siguientes.
class FuenteImportacion {
  FuenteImportacion({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.formato,
    this.cuentaId,
    this.columnas,
    this.ultimaCarga,
  });

  final String id;
  final String nombre;
  final TipoFuente tipo;
  final FormatoArchivo formato;

  /// Cuenta de la app a la que van los movimientos.
  final String? cuentaId;
  final PerfilImportacion? columnas;
  final DateTime? ultimaCarga;

  FuenteImportacion copiar({
    String? nombre,
    TipoFuente? tipo,
    FormatoArchivo? formato,
    String? cuentaId,
    bool quitarCuenta = false,
    PerfilImportacion? columnas,
    bool quitarColumnas = false,
    DateTime? ultimaCarga,
  }) => FuenteImportacion(
    id: id,
    nombre: nombre ?? this.nombre,
    tipo: tipo ?? this.tipo,
    formato: formato ?? this.formato,
    cuentaId: quitarCuenta ? null : (cuentaId ?? this.cuentaId),
    columnas: quitarColumnas ? null : (columnas ?? this.columnas),
    ultimaCarga: ultimaCarga ?? this.ultimaCarga,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'tipo': tipo.name,
    'formato': formato.name,
    'cuentaId': cuentaId,
    'columnas': columnas?.toJson(),
    'ultimaCarga': ultimaCarga?.toIso8601String(),
  };

  factory FuenteImportacion.fromJson(Map<String, dynamic> j) => FuenteImportacion(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    tipo: TipoFuente.values.asNameMap()[j['tipo']] ?? TipoFuente.banco,
    formato: FormatoArchivo.values.asNameMap()[j['formato']] ?? FormatoArchivo.csv,
    cuentaId: j['cuentaId'] as String?,
    columnas: j['columnas'] == null
        ? null
        : PerfilImportacion.fromJson(j['columnas'] as Map<String, dynamic>),
    ultimaCarga: j['ultimaCarga'] == null ? null : DateTime.tryParse(j['ultimaCarga'] as String),
  );
}

/// Adivina la fila de encabezados: la primera (de las 15 primeras) que tenga un texto que
/// parezca "fecha" y al menos otra columna con texto.
int detectarFilaEncabezado(List<List<String>> filas) {
  for (var i = 0; i < filas.length && i < 15; i++) {
    final f = filas[i].map((c) => c.toLowerCase()).toList();
    if (f.any((c) => c.contains('fecha') || c == 'date') &&
        f.where((c) => c.isNotEmpty).length >= 3) {
      return i;
    }
  }
  return 0;
}

/// Adivina qué columna es cada cosa según los nombres de los encabezados.
({int? fecha, int? descripcion, int? monto, int? debito, int? credito}) detectarColumnas(
  List<String> encabezados,
) {
  final e = encabezados.map((c) => c.toLowerCase()).toList();
  int? buscar(List<String> palabras, {Set<int> sin = const {}}) {
    for (final p in palabras) {
      for (var i = 0; i < e.length; i++) {
        if (!sin.contains(i) && e[i].contains(p)) return i;
      }
    }
    return null;
  }

  final fecha = buscar(['fecha de movimiento', 'fecha contable', 'fecha', 'date']);
  final descripcion = buscar(
    ['descrip', 'concepto', 'detalle', 'movimiento', 'referencia', 'comercio', 'description'],
    sin: {?fecha},
  );
  final debito = buscar(['débito', 'debito', 'cargo', 'retiro', 'debit']);
  final credito = buscar(['crédito', 'credito', 'abono', 'depósito', 'deposito', 'credit']);
  final monto = debito != null && credito != null
      ? null
      : buscar(['monto', 'importe', 'valor', 'amount']);
  return (fecha: fecha, descripcion: descripcion, monto: monto, debito: debito, credito: credito);
}
