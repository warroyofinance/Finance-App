/// Palabras cortas que van en minúscula dentro de un título (salvo al empezar).
const _menores = {
  'a',
  'al',
  'con',
  'de',
  'del',
  'e',
  'el',
  'en',
  'la',
  'las',
  'lo',
  'los',
  'o',
  'para',
  'por',
  'u',
  'un',
  'una',
  'y',
};

/// Títulos con cada palabra en mayúscula, salvo los conectores cortos:
/// "Carga de datos" → "Carga de Datos", "Inventario personal" → "Inventario Personal".
/// Las palabras que ya traen mayúsculas (IA, SINPE, BCR) quedan igual.
String enTitulo(String texto) {
  var primera = true;
  return texto.splitMapJoin(
    RegExp(r'[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]+'),
    onMatch: (m) {
      final p = m[0]!;
      final esPrimera = primera;
      primera = false;
      if (p != p.toLowerCase()) return p; // ya tiene mayúsculas
      if (!esPrimera && _menores.contains(p)) return p;
      return p[0].toUpperCase() + p.substring(1);
    },
    onNonMatch: (s) {
      // Después de un punto o dos puntos empieza otra frase.
      if (s.contains(RegExp(r'[.:]\s'))) primera = true;
      return s;
    },
  );
}
