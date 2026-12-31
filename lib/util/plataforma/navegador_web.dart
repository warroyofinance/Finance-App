import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('financeMargenes')
external JSArray<JSNumber> _margenes();

@JS('financeLlave')
external _Llave get _llave;

extension type _Llave(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> disponible();
  external JSPromise<JSString> crear(JSString correo);
  external JSPromise<JSString> usar(JSString id);
  external JSPromise<JSString> cifrar(JSString secreto, JSString texto);
  external JSPromise<JSString> descifrar(JSString secreto, JSString cifrado);
}

(double, double) margenesNavegador() {
  try {
    final m = _margenes().toDart;
    return (m[0].toDartDouble, m[1].toDartDouble);
  } catch (_) {
    return (0, 0);
  }
}

Future<bool> llaveDisponible() async {
  try {
    return (await _llave.disponible().toDart).toDart;
  } catch (_) {
    return false;
  }
}

/// Crea la llave de Face ID. Hay que llamarla directo desde el toque de un botón (Safari solo
/// deja pedir Face ID como respuesta inmediata a un toque).
Future<({String id, String secreto, bool prf})> crearLlave(String correo) async {
  final j = jsonDecode((await _llave.crear(correo.toJS).toDart).toDart) as Map<String, dynamic>;
  return (id: j['id'] as String, secreto: j['secreto'] as String, prf: j['prf'] == true);
}

Future<String> usarLlave(String id) async => (await _llave.usar(id.toJS).toDart).toDart;

Future<String> cifrarConLlave(String secreto, String texto) async =>
    (await _llave.cifrar(secreto.toJS, texto.toJS).toDart).toDart;

Future<String> descifrarConLlave(String secreto, String cifrado) async =>
    (await _llave.descifrar(secreto.toJS, cifrado.toJS).toDart).toDart;

Map<String, String> parametrosEnlace() => Uri.base.queryParameters;

void limpiarEnlace() {
  final u = Uri.base;
  if (u.query.isEmpty) return;
  web.window.history.replaceState(null, '', u.replace(query: '').toString().replaceAll('?', ''));
}

/// Ícono de la pestaña del navegador según el tema.
void ponerFavicon(String ruta) {
  final link = web.document.querySelector('link[rel="icon"]');
  if (link != null) (link as web.HTMLLinkElement).href = ruta;
}
