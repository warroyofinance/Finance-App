import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:finanzas_flutter/data/finanzas_store.dart';
import 'package:finanzas_flutter/models/movimiento.dart';
import 'package:finanzas_flutter/util/gemini.dart';
import 'package:finanzas_flutter/util/importar.dart';
import 'package:flutter_test/flutter_test.dart';

/// Un .xlsx mínimo (zip con XML) con textos compartidos, un texto en línea y números.
Uint8List xlsxDePrueba() {
  const libro =
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="Movs" sheetId="1" r:id="rId1"/></sheets></workbook>';
  const rels =
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="worksheet" Target="worksheets/hoja.xml"/></Relationships>';
  const compartidos =
      '<sst><si><t>Fecha</t></si><si><t>Descripción</t></si><si><t>Monto</t></si>'
      '<si><r><t>SUPER</t></r><r><t> ÉXITO</t></r></si></sst>';
  const hoja =
      '<worksheet><sheetData>'
      '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c>'
      '<c r="C1" t="s"><v>2</v></c></row>'
      '<row r="2"><c r="A2"><v>46295</v></c><c r="B2" t="s"><v>3</v></c>'
      '<c r="C2"><v>-15000.5</v></c></row>'
      '<row r="3"><c r="A3" t="inlineStr"><is><t>01/10/2026</t></is></c>'
      '<c r="C3"><v>250000</v></c></row>'
      '</sheetData></worksheet>';
  final zip = Archive()
    ..addFile(ArchiveFile.string('xl/workbook.xml', libro))
    ..addFile(ArchiveFile.string('xl/_rels/workbook.xml.rels', rels))
    ..addFile(ArchiveFile.string('xl/sharedStrings.xml', compartidos))
    ..addFile(ArchiveFile.string('xl/worksheets/hoja.xml', hoja));
  return Uint8List.fromList(ZipEncoder().encode(zip));
}

void main() {
  group('Leer estados de cuenta', () {
    test('CSV con punto y coma, comillas y encabezado más abajo', () {
      const csv =
          'Banco de Costa Rica\n'
          'Cuenta;123-45\n'
          '\n'
          'Fecha;Descripción;Débito;Crédito\n'
          '30/09/2026;"WALMART; ESCAZU";15.000,50;\n'
          '01/10/2026;SALARIO;;500.000,00\n';
      final t = leerTabla(Uint8List.fromList(utf8.encode(csv)), 'estado.csv');
      expect(t[2], ['Fecha', 'Descripción', 'Débito', 'Crédito']);
      expect(t[3][1], 'WALMART; ESCAZU');
      expect(detectarFilaEncabezado(t), 2);
      final c = detectarColumnas(t[2]);
      expect((c.fecha, c.descripcion, c.debito, c.credito, c.monto), (0, 1, 2, 3, null));
    });

    test('CSV en Latin-1 (como exportan algunos bancos)', () {
      final bytes = Uint8List.fromList(
        latin1.encode('Fecha,Descripción,Monto\n1/9/2026,Café,-1500\n'),
      );
      final t = leerTabla(bytes, 'x.csv');
      expect(t[0][1], 'Descripción');
      expect(t[1], ['1/9/2026', 'Café', '-1500']);
    });

    test('Excel .xlsx: primera hoja, textos compartidos y fechas de Excel', () {
      final t = leerTabla(xlsxDePrueba(), 'movs.xlsx');
      expect(t[0], ['Fecha', 'Descripción', 'Monto']);
      expect(t[1], ['46295', 'SUPER ÉXITO', '-15000.5']);
      expect(t[2], ['01/10/2026', '', '250000']);
      expect(leerFecha(t[1][0]), DateTime(2026, 9, 30));
    });

    test('.xls viejo avisa que hay que guardarlo como .xlsx o .csv', () {
      expect(() => leerTabla(Uint8List(4), 'viejo.xls'), throwsFormatException);
    });

    test('montos en los formatos de los bancos', () {
      expect(leerMontoBanco('₡1,234,567.89'), 1234567.89);
      expect(leerMontoBanco('1.234.567,89'), 1234567.89);
      expect(leerMontoBanco('-5,000.00'), -5000);
      expect(leerMontoBanco('(5,000.00)'), -5000);
      expect(leerMontoBanco('5,000.00-'), -5000);
      expect(leerMontoBanco('USD 12.50'), 12.5);
      expect(leerMontoBanco('1,5'), 1.5);
      expect(leerMontoBanco('1.234.567'), 1234567);
      expect(leerMontoBanco('15000'), 15000);
      expect(leerMontoBanco(''), isNull);
      expect(leerMontoBanco('N/A'), isNull);
    });

    test('fechas en los formatos de los bancos', () {
      expect(leerFecha('30/09/2026'), DateTime(2026, 9, 30));
      expect(leerFecha('30-09-26'), DateTime(2026, 9, 30));
      expect(leerFecha('2026-09-30T10:15:00'), DateTime(2026, 9, 30));
      expect(leerFecha('05/10/2026 14:22'), DateTime(2026, 10, 5), reason: 'día/mes');
      expect(leerFecha('09/30/2026'), DateTime(2026, 9, 30), reason: 'mes/día si no hay duda');
      expect(leerFecha('30 SEP 2026'), DateTime(2026, 9, 30));
      expect(leerFecha('1-set-26'), DateTime(2026, 9, 1));
      expect(leerFecha('31/02/2026'), isNull);
      expect(leerFecha('Saldo anterior'), isNull);
    });

    test('perfil: reconoce el mismo archivo por sus encabezados', () {
      final p = PerfilImportacion(
        nombre: 'BCR',
        encabezados: ['fecha', 'descripción', 'débito', 'crédito'],
        filaEncabezado: 2,
        colFecha: 0,
        colDescripcion: 1,
        colDebito: 2,
        colCredito: 3,
      );
      expect(p.reconoce(['Fecha', 'Descripción', 'Débito', 'Crédito']), isTrue);
      expect(p.reconoce(['Fecha', 'Detalle', 'Monto']), isFalse);
      final copia = PerfilImportacion.fromJson(jsonDecode(jsonEncode(p.toJson())));
      expect(copia.colCredito, 3);
      expect(copia.colMonto, isNull);
    });
  });

  group('Asistente con IA', () {
    test('lee la respuesta de Gemini y solo acepta categorías y métodos que existen', () {
      const salida = '''```json
[
 {"fecha": "2026-09-29", "tipo": "gasto", "monto": 5000, "moneda": "CRC", "descripcion": "Bus", "categoria": "transporte", "metodo": "sinpe móvil", "confianza": "alta"},
 {"fecha": "raro", "tipo": "ingreso", "monto": "20,000", "descripcion": "Pago", "categoria": "Inventada", "confianza": "baja"},
 {"tipo": "gasto", "monto": 2.99, "moneda": "USD", "descripcion": "Spotify"},
 {"tipo": "gasto", "monto": 0, "descripcion": "nada"}
]
```''';
      final b = leerBorradores(
        salida,
        categoriasGasto: ['Comida', 'Transporte'],
        categoriasIngreso: ['Salario', 'Otros ingresos'],
        metodos: ['Efectivo', 'SINPE Móvil'],
        hoy: DateTime(2026, 9, 30, 15),
      );
      expect(b, hasLength(3), reason: 'se descarta el de monto 0');
      expect(b[0].fecha, DateTime(2026, 9, 29));
      expect(b[0].categoria, 'Transporte');
      expect(b[0].metodo, 'SINPE Móvil');
      expect(b[1].tipo, TipoMovimiento.ingreso);
      expect(b[1].monto, 20000);
      expect(b[1].fecha, DateTime(2026, 9, 30), reason: 'sin fecha válida → hoy');
      expect(b[1].categoria, isNull);
      expect(b[1].confianza, 'baja');
      expect(b[2].moneda, 'USD');
    });

    test('respuesta ilegible da un error claro', () {
      expect(
        () => leerBorradores(
          'no sé',
          categoriasGasto: const [],
          categoriasIngreso: const [],
          metodos: const [],
          hoy: DateTime(2026),
        ),
        throwsA(isA<ErrorIA>()),
      );
    });

    test('sin clave no llama a internet', () async {
      await expectLater(
        analizarConIA(
          apiKey: '',
          texto: 'gasté 5000',
          categoriasGasto: const [],
          categoriasIngreso: const [],
          metodos: const [],
        ),
        throwsA(isA<ErrorIA>()),
      );
    });
  });

  group('Importar al store', () {
    test('duplicados, categoría sugerida y registrar varios', () async {
      final s = FinanzasStore()..cargando = false;
      await s.guardarMovimiento(
        Movimiento(
          id: 'w',
          tipo: TipoMovimiento.egreso,
          monto: 15000.5,
          categoria: 'Comida',
          fecha: DateTime(2026, 9, 30),
          descripcion: 'WALMART ESCAZU 0231',
        ),
      );
      expect(
        s.esDuplicado(fecha: DateTime(2026, 9, 30), tipo: TipoMovimiento.egreso, monto: 15000.5),
        isTrue,
      );
      expect(
        s.esDuplicado(fecha: DateTime(2026, 9, 29), tipo: TipoMovimiento.egreso, monto: 15000.5),
        isFalse,
      );
      expect(s.categoriaSugerida('WALMART ESCAZU 9999', TipoMovimiento.egreso), 'Comida');
      expect(s.categoriaSugerida('Walmart Curridabat', TipoMovimiento.egreso), 'Comida');
      expect(s.categoriaSugerida('UBER', TipoMovimiento.egreso), isNull);

      await s.registrarVarios([
        for (var i = 0; i < 3; i++)
          Movimiento(
            id: 'n$i',
            tipo: TipoMovimiento.egreso,
            monto: 1000,
            categoria: 'Otros gastos',
            fecha: DateTime(2026, 9, 30),
          ),
      ]);
      expect(s.todos, hasLength(4));

      await s.guardarFuente(
        FuenteImportacion(
          id: 'f1',
          nombre: 'Money Manager',
          tipo: TipoFuente.aplicacion,
          formato: FormatoArchivo.excel,
        ),
      );
      final f = s.fuente('f1')!;
      expect(f.columnas, isNull, reason: 'las columnas se configuran con el primer archivo');
      await s.guardarFuente(
        f.copiar(
          columnas: PerfilImportacion(
            nombre: 'Money Manager',
            encabezados: const ['fecha'],
            filaEncabezado: 0,
            colFecha: 0,
            colDescripcion: 1,
            colMonto: 2,
            colCategoria: 3,
          ),
        ),
      );
      expect(s.fuentesImportacion, hasLength(1), reason: 'mismo id reemplaza');
      expect(s.fuente('f1')!.columnas!.colCategoria, 3);
      final copia = FuenteImportacion.fromJson(jsonDecode(jsonEncode(s.fuente('f1')!.toJson())));
      expect(copia.tipo, TipoFuente.aplicacion);
      expect(copia.formato, FormatoArchivo.excel);
      expect(copia.columnas!.colCategoria, 3);
    });

    test('los perfiles viejos pasan a ser bancos con sus columnas', () async {
      final archivo = File('${Directory.systemTemp.path}/finanzas_perfiles_test.json')
        ..writeAsStringSync(
          jsonEncode({
            'version': 5,
            'perfilesImportacion': [
              {
                'nombre': 'BCR',
                'encabezados': ['fecha'],
                'filaEncabezado': 2,
                'colFecha': 0,
                'colDescripcion': 1,
                'colDebito': 2,
                'colCredito': 3,
              },
            ],
          }),
        );
      addTearDown(archivo.deleteSync);
      final s = FinanzasStore()..cargando = false;
      await s.importar(archivo.readAsStringSync());
      final bcr = s.fuentesImportacion.single;
      expect(bcr.nombre, 'BCR');
      expect(bcr.tipo, TipoFuente.banco);
      expect(bcr.columnas!.filaEncabezado, 2);
    });
  });
}
