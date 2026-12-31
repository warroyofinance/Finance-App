/// Márgenes de la pantalla (arriba, abajo) que el navegador no le pasa a Flutter.
(double, double) margenesNavegador() => (0, 0);

Future<bool> llaveDisponible() async => false;

Future<({String id, String secreto, bool prf})> crearLlave(String correo) =>
    throw UnsupportedError('Solo en la versión web');

Future<String> usarLlave(String id) => throw UnsupportedError('Solo en la versión web');

Future<String> cifrarConLlave(String secreto, String texto) =>
    throw UnsupportedError('Solo en la versión web');

Future<String> descifrarConLlave(String secreto, String cifrado) =>
    throw UnsupportedError('Solo en la versión web');

/// Parámetros del enlace con que se abrió la app (atajos del iPhone).
Map<String, String> parametrosEnlace() => const {};

/// Quita los parámetros del enlace (para no volver a registrar al recargar).
void limpiarEnlace() {}

/// Ícono de la pestaña del navegador (solo web).
void ponerFavicon(String ruta) {}
