import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import '../models/movimiento.dart';

import 'package:http/http.dart' as http;

/// Asistente de Carga de datos: convierte lo que escribís o dictás ("gasté 5,000 en el bus
/// y 3,000 en café") o la foto de una factura en movimientos. Nunca registra nada solo:
/// devuelve borradores que se revisan antes de guardarlos.
///
/// Usa la API key gratis de Google AI Studio (Gemini) que se pega en Configuración; solo se
/// envía a Google.

/// "-latest" apunta siempre al modelo flash vigente de Google.
const _modelo = 'gemini-flash-latest';

class BorradorIA {
  BorradorIA({
    required this.fecha,
    required this.tipo,
    required this.monto,
    required this.descripcion,
    this.moneda,
    this.categoria,
    this.metodo,
    this.confianza = 'media',
  });

  final DateTime fecha;
  final TipoMovimiento tipo;
  final double monto;
  final String descripcion;

  /// 'USD' si se habló de dólares; null = moneda principal.
  final String? moneda;
  final String? categoria;
  final String? metodo;

  /// 'alta', 'media' o 'baja'.
  final String confianza;
}

class ErrorIA implements Exception {
  const ErrorIA(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}

String _normal(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[áà]'), 'a')
    .replaceAll(RegExp('[éè]'), 'e')
    .replaceAll(RegExp('[íì]'), 'i')
    .replaceAll(RegExp('[óò]'), 'o')
    .replaceAll(RegExp('[úùü]'), 'u')
    .trim();

String _instrucciones({
  required List<String> gastos,
  required List<String> ingresos,
  required List<String> metodos,
  required DateTime hoy,
}) {
  final fecha =
      '${hoy.year}-${hoy.month.toString().padLeft(2, '0')}-${hoy.day.toString().padLeft(2, '0')}';
  return '''Eres un asistente que convierte lo que un usuario en Costa Rica escribe o dicta (ya transcrito a texto) o la foto de una factura/recibo, en movimientos para su app de finanzas personales. La moneda por defecto son colones (CRC), salvo que se mencionen claramente dólares ("\$", "dólares", "USD").

Hoy es $fecha. Si no se menciona una fecha, usa hoy. Si se menciona algo relativo ("ayer", "el lunes pasado"), calcula la fecha real a partir de hoy.

Categorías de gasto (usa el nombre EXACTO o null): ${gastos.join(', ')}
Categorías de ingreso (usa el nombre EXACTO o null): ${ingresos.join(', ')}
Métodos de pago (usa el nombre EXACTO o null si no se menciona): ${metodos.join(', ')}

Responde ÚNICAMENTE con un arreglo JSON, sin texto ni markdown alrededor, con esta forma exacta:
[{"fecha": "AAAA-MM-DD", "tipo": "gasto" o "ingreso", "monto": número positivo, "moneda": "CRC" o "USD", "descripcion": "texto corto (comercio o concepto)", "categoria": "nombre exacto o null", "metodo": "nombre exacto o null", "confianza": "alta", "media" o "baja"}]

Reglas:
- Si se mencionan varios movimientos distintos, devuelve un objeto por cada uno.
- Si es la foto de una factura con varios productos, devuelve UN SOLO movimiento con el total de la factura (comercio + total), a menos que claramente sean pagos separados.
- "confianza" baja si el monto, la fecha o de qué se trata no quedaron claros.
- Nunca inventes movimientos que no se mencionaron ni que no se ven en la foto.
- Si no hay ningún movimiento reconocible, responde [].''';
}

/// Envía el texto o la imagen a Gemini y devuelve los borradores.
Future<List<BorradorIA>> analizarConIA({
  required String apiKey,
  String? texto,
  Uint8List? imagen,
  String tipoImagen = 'image/jpeg',
  required List<String> categoriasGasto,
  required List<String> categoriasIngreso,
  required List<String> metodos,
  DateTime? hoy,
}) async {
  if (apiKey.trim().isEmpty) {
    throw const ErrorIA('Falta la API key de Gemini. Pegala en Configuración → Asistente con IA.');
  }
  final ahora = hoy ?? DateTime.now();
  final partes = <Map<String, dynamic>>[
    if (imagen != null) ...[
      {
        'inline_data': {'mime_type': tipoImagen, 'data': base64Encode(imagen)},
      },
      {'text': 'Esta es la foto de la factura/recibo. Extrae el/los movimiento(s).'},
    ],
    if (texto != null && texto.trim().isNotEmpty) {'text': texto.trim()},
  ];
  if (partes.isEmpty) throw const ErrorIA('Escribí algo o elegí una foto.');

  final cuerpo = jsonEncode({
    'system_instruction': {
      'parts': [
        {
          'text': _instrucciones(
            gastos: categoriasGasto,
            ingresos: categoriasIngreso,
            metodos: metodos,
            hoy: ahora,
          ),
        },
      ],
    },
    'contents': [
      {'role': 'user', 'parts': partes},
    ],
    'generationConfig': {'temperature': 0, 'responseMimeType': 'application/json'},
  });

  final (codigo, respuestaTexto) = await _postIA(apiKey, cuerpo, const Duration(seconds: 60));

  if (codigo == 400 || codigo == 401 || codigo == 403) {
    throw const ErrorIA('La API key de Gemini no es válida. Revisala en Configuración.');
  }
  if (codigo == 429) {
    throw const ErrorIA('Se acabó la cuota gratis de Gemini por ahora. Probá más tarde.');
  }
  if (codigo != 200) {
    throw ErrorIA('La IA respondió con un error ($codigo). Probá de nuevo.');
  }

  final json = jsonDecode(respuestaTexto) as Map<String, dynamic>;
  final candidatos = json['candidates'] as List<dynamic>?;
  final partesRespuesta =
      ((candidatos?.firstOrNull as Map<String, dynamic>?)?['content']
              as Map<String, dynamic>?)?['parts']
          as List<dynamic>?;
  final salida = partesRespuesta?.map((p) => (p as Map<String, dynamic>)['text'] ?? '').join();
  if (salida == null || salida.isEmpty) throw const ErrorIA('La IA no devolvió nada.');
  return leerBorradores(
    salida,
    categoriasGasto: categoriasGasto,
    categoriasIngreso: categoriasIngreso,
    metodos: metodos,
    hoy: ahora,
  );
}

/// Convierte la respuesta JSON de la IA en borradores válidos (descarta lo que no sirve y
/// solo acepta categorías y métodos que existen).
List<BorradorIA> leerBorradores(
  String salida, {
  required List<String> categoriasGasto,
  required List<String> categoriasIngreso,
  required List<String> metodos,
  required DateTime hoy,
}) {
  final inicio = salida.indexOf('[');
  final fin = salida.lastIndexOf(']');
  if (inicio < 0 || fin < inicio) {
    throw const ErrorIA('La IA no devolvió un resultado que se pudiera leer. Probá de nuevo.');
  }
  final lista = jsonDecode(salida.substring(inicio, fin + 1));
  if (lista is! List) throw const ErrorIA('La IA no devolvió una lista de movimientos.');

  String? buscar(Object? nombre, List<String> opciones) {
    if (nombre is! String) return null;
    final n = _normal(nombre);
    return opciones.where((o) => _normal(o) == n).firstOrNull;
  }

  final resultado = <BorradorIA>[];
  for (final item in lista) {
    if (item is! Map) continue;
    final monto = switch (item['monto']) {
      final num n => n.toDouble().abs(),
      final String s => double.tryParse(s.replaceAll(',', ''))?.abs(),
      _ => null,
    };
    if (monto == null || monto == 0 || !monto.isFinite) continue;
    final tipo = item['tipo'] == 'ingreso' ? TipoMovimiento.ingreso : TipoMovimiento.egreso;
    final fecha = item['fecha'] is String ? DateTime.tryParse(item['fecha'] as String) : null;
    final confianza = item['confianza'];
    resultado.add(
      BorradorIA(
        fecha: fecha == null
            ? DateTime(hoy.year, hoy.month, hoy.day)
            : DateTime(fecha.year, fecha.month, fecha.day),
        tipo: tipo,
        monto: monto,
        descripcion: (item['descripcion'] as String?)?.trim() ?? '',
        moneda: item['moneda'] == 'USD' ? 'USD' : null,
        categoria: buscar(
          item['categoria'],
          tipo == TipoMovimiento.ingreso ? categoriasIngreso : categoriasGasto,
        ),
        metodo: buscar(item['metodo'], metodos),
        confianza: confianza is String && ['alta', 'media', 'baja'].contains(confianza)
            ? confianza
            : 'media',
      ),
    );
  }
  return resultado;
}

/// Llama a Gemini y devuelve el texto de la respuesta (lanza [ErrorIA] con un mensaje claro).
Future<String> _generar({
  required String apiKey,
  required String instrucciones,
  required List<Map<String, dynamic>> contenidos,
  bool json = false,
}) async {
  if (apiKey.trim().isEmpty) {
    throw const ErrorIA('Falta la API key de Gemini. Pegala en Configuración → Asistente con IA.');
  }
  final cuerpo = jsonEncode({
    'system_instruction': {
      'parts': [
        {'text': instrucciones},
      ],
    },
    'contents': contenidos,
    'generationConfig': {
      'temperature': json ? 0 : 0.4,
      if (json) 'responseMimeType': 'application/json',
    },
  });
  final (codigo, texto) = await _postIA(apiKey, cuerpo, const Duration(seconds: 90));
  if (codigo == 400 || codigo == 401 || codigo == 403) {
    throw const ErrorIA('La API key de Gemini no es válida. Revisala en Configuración.');
  }
  if (codigo == 429) {
    throw const ErrorIA('Se acabó la cuota gratis de Gemini por ahora. Probá más tarde.');
  }
  if (codigo != 200) throw ErrorIA('La IA respondió con un error ($codigo). Probá de nuevo.');
  final j = jsonDecode(texto) as Map<String, dynamic>;
  final partes =
      (((j['candidates'] as List<dynamic>?)?.firstOrNull as Map<String, dynamic>?)?['content']
              as Map<String, dynamic>?)?['parts']
          as List<dynamic>?;
  final salida = partes?.map((p) => (p as Map<String, dynamic>)['text'] ?? '').join() ?? '';
  if (salida.trim().isEmpty) throw const ErrorIA('La IA no devolvió nada.');
  return salida;
}

/// Agente IA: responde preguntas sobre las finanzas de la persona con base en [contexto]
/// (un resumen de sus datos). [historial] son los mensajes anteriores (true = la persona).
Future<String> preguntarFinanzas({
  required String apiKey,
  required String contexto,
  required List<(bool, String)> historial,
  required String pregunta,
}) => _generar(
  apiKey: apiKey,
  instrucciones:
      'Eres el asistente financiero personal de la app Finance de un usuario en Costa Rica. '
      'Respondes en español, claro y breve, con montos en el formato de la app (ej. ₡12,500.00). '
      'Usa SOLO los datos de abajo; si algo no está, dilo y sugiere dónde registrarlo en la app. '
      'No inventes números. Puedes analizar gastos, pagos próximos, sobres, ahorros, créditos y '
      'presupuestos, y dar recomendaciones prácticas. No des asesoría de inversión.\n\n'
      'DATOS DEL USUARIO (actualizados ahora):\n$contexto',
  contenidos: [
    for (final (persona, texto) in historial)
      {
        'role': persona ? 'user' : 'model',
        'parts': [
          {'text': texto},
        ],
      },
    {
      'role': 'user',
      'parts': [
        {'text': pregunta},
      ],
    },
  ],
);

/// Datos de un crédito leídos de un documento (cotización, contrato, tabla de pagos).
/// Lo que no venga en el documento queda en null para completarlo a mano.
class CreditoDetectado {
  const CreditoDetectado({
    this.entidad,
    this.numero,
    this.tipo,
    this.producto,
    this.moneda,
    this.valorBien,
    this.montoFinanciado,
    this.plazoMeses,
    this.tasaAnual,
    this.cuota,
    this.seguroMensual,
    this.primerPago,
    this.nota,
  });

  final String? entidad;
  final String? numero;

  /// 'prestamo' o 'cuotas'.
  final String? tipo;
  final String? producto;

  /// 'CRC' o 'USD'.
  final String? moneda;
  final double? valorBien;
  final double? montoFinanciado;
  final int? plazoMeses;
  final double? tasaAnual;
  final double? cuota;
  final double? seguroMensual;
  final DateTime? primerPago;
  final String? nota;

  static double? _num(Object? v) => switch (v) {
    final num n => n.toDouble(),
    final String s => double.tryParse(s.replaceAll(RegExp(r'[^0-9.\-]'), '')),
    _ => null,
  };

  static String? _texto(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  factory CreditoDetectado.fromJson(Map<String, dynamic> j) => CreditoDetectado(
    entidad: _texto(j['entidad']),
    numero: _texto(j['numero']),
    tipo: j['tipo'] == 'cuotas' ? 'cuotas' : (j['tipo'] == 'prestamo' ? 'prestamo' : null),
    producto: _texto(j['producto']),
    moneda: j['moneda'] == 'USD' ? 'USD' : (j['moneda'] == 'CRC' ? 'CRC' : null),
    valorBien: _num(j['valorBien']),
    montoFinanciado: _num(j['montoFinanciado']),
    plazoMeses: _num(j['plazoMeses'])?.round(),
    tasaAnual: _num(j['tasaAnual']),
    cuota: _num(j['cuota']),
    seguroMensual: _num(j['seguroMensual']),
    primerPago: j['primerPago'] is String ? DateTime.tryParse(j['primerPago'] as String) : null,
    nota: _texto(j['nota']),
  );
}

/// Lee un documento de crédito: un PDF o imagen (se manda tal cual) o el texto de un Excel/CSV.
Future<CreditoDetectado> leerCreditoConIA({
  required String apiKey,
  Uint8List? archivo,
  String mime = 'application/pdf',
  String? texto,
}) async {
  final salida = await _generar(
    apiKey: apiKey,
    json: true,
    instrucciones:
        'Extraes los datos de un crédito o financiamiento (cotización, contrato, estado de '
        'cuenta o tabla de amortización de un banco en Costa Rica). Responde SOLO un objeto '
        'JSON con estas claves (null si el dato NO aparece; nunca inventes): '
        '{"entidad": banco o tienda, "numero": número de crédito/operación/cotización, '
        '"tipo": "prestamo" o "cuotas" (compra a cuotas/tasa 0), "producto": vehículo o '
        'producto financiado, "moneda": "CRC" o "USD", "valorBien": precio del bien, '
        '"montoFinanciado": monto del crédito, "plazoMeses": número, "tasaAnual": tasa anual en '
        'porcentaje (ej. 9.5), "cuota": cuota mensual total, "seguroMensual": seguros/cargos '
        'mensuales incluidos en la cuota, "primerPago": fecha de la primera cuota AAAA-MM-DD, '
        '"nota": otros datos útiles en una línea}. Números sin símbolos ni separadores de miles.',
    contenidos: [
      {
        'role': 'user',
        'parts': [
          if (archivo != null)
            {
              'inline_data': {'mime_type': mime, 'data': base64Encode(archivo)},
            },
          if (texto != null) {'text': 'Contenido del archivo:\n$texto'},
          {'text': 'Extrae los datos del crédito.'},
        ],
      },
    ],
  );
  final inicio = salida.indexOf('{');
  final fin = salida.lastIndexOf('}');
  if (inicio < 0 || fin < inicio) {
    throw const ErrorIA('No se pudieron leer los datos del documento. Probá con otro archivo.');
  }
  final j = jsonDecode(salida.substring(inicio, fin + 1));
  if (j is! Map<String, dynamic>) throw const ErrorIA('La IA no devolvió los datos del crédito.');
  return CreditoDetectado.fromJson(j);
}

/// Pide a Gemini (funciona igual en Windows y en el navegador).
Future<(int, String)> _postIA(String apiKey, String cuerpo, Duration limite) async {
  try {
    final r = await http
        .post(
          Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$_modelo:generateContent',
          ),
          headers: {
            'Content-Type': 'application/json; charset=utf-8',
            'x-goog-api-key': apiKey.trim(),
          },
          body: utf8.encode(cuerpo),
        )
        .timeout(limite);
    return (r.statusCode, utf8.decode(r.bodyBytes));
  } on TimeoutException {
    throw const ErrorIA('La IA tardó demasiado en responder. Probá de nuevo.');
  } on http.ClientException {
    throw const ErrorIA('No se pudo conectar con la IA. Revisá tu conexión a internet.');
  } catch (e) {
    throw ErrorIA('No se pudo conectar con la IA ($e).');
  }
}
