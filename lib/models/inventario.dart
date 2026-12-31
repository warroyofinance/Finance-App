/// Cómo está un artículo del inventario personal.
enum EstadoArticulo {
  enUso('En uso'),
  guardado('Guardado'),
  prestado('Prestado'),
  danado('Dañado');

  const EstadoArticulo(this.nombre);

  final String nombre;
}

const categoriasInventarioBase = [
  'Electrónica',
  'Hogar',
  'Muebles',
  'Ropa y accesorios',
  'Herramientas',
  'Vehículo',
  'Deporte',
  'Documentos',
  'Otros',
];

/// Algo que tenés: para saber qué es, cuánto vale, dónde está y a quién se lo prestaste.
class Articulo {
  Articulo({
    required this.id,
    required this.nombre,
    this.categoria = 'Otros',
    this.marca = '',
    this.serie = '',
    this.estado = EstadoArticulo.enUso,
    this.valor = 0,
    this.fechaAdquisicion,
    this.ubicacion = '',
    this.prestadoA = '',
    this.nota = '',
    this.imagen,
  });

  final String id;
  final String nombre;
  final String categoria;

  /// Marca y modelo.
  final String marca;

  /// Número de serie (o IMEI, placa...).
  final String serie;
  final EstadoArticulo estado;

  /// Cuánto vale (o costó).
  final double valor;
  final DateTime? fechaAdquisicion;

  /// Dónde está guardado (ej. "Closet del cuarto").
  final String ubicacion;
  final String prestadoA;
  final String nota;

  /// Nombre del archivo de la foto en la carpeta de imágenes de la app.
  final String? imagen;

  Articulo copiar({String? imagen, bool quitarImagen = false}) => Articulo(
    id: id,
    nombre: nombre,
    categoria: categoria,
    marca: marca,
    serie: serie,
    estado: estado,
    valor: valor,
    fechaAdquisicion: fechaAdquisicion,
    ubicacion: ubicacion,
    prestadoA: prestadoA,
    nota: nota,
    imagen: quitarImagen ? null : (imagen ?? this.imagen),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'categoria': categoria,
    'marca': marca,
    'serie': serie,
    'estado': estado.name,
    'valor': valor,
    'fechaAdquisicion': fechaAdquisicion?.toIso8601String(),
    'ubicacion': ubicacion,
    'prestadoA': prestadoA,
    'nota': nota,
    'imagen': imagen,
  };

  factory Articulo.fromJson(Map<String, dynamic> j) => Articulo(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    categoria: (j['categoria'] as String?) ?? 'Otros',
    marca: (j['marca'] as String?) ?? '',
    serie: (j['serie'] as String?) ?? '',
    estado: EstadoArticulo.values.asNameMap()[j['estado']] ?? EstadoArticulo.enUso,
    valor: (j['valor'] as num?)?.toDouble() ?? 0,
    fechaAdquisicion: j['fechaAdquisicion'] == null
        ? null
        : DateTime.parse(j['fechaAdquisicion'] as String),
    ubicacion: (j['ubicacion'] as String?) ?? '',
    prestadoA: (j['prestadoA'] as String?) ?? '',
    nota: (j['nota'] as String?) ?? '',
    imagen: j['imagen'] as String?,
  );
}
