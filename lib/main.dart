import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/finanzas_store.dart';
import 'data/nube.dart';
import 'screens/login_screen.dart';
import 'screens/panel_screen.dart';
import 'util/actualizar.dart';
import 'util/navegador.dart';
import 'util/registro_rapido.dart';
import 'util/tema.dart';
import 'util/ventana.dart';

const nombreApp = 'Finance';
const versionApp = '0.34.0';

/// Código fuente publicado de esta app (GPL-3.0).
const urlCodigo = 'https://github.com/warroyofinance/Finance-App/tree/codigo';

Future<void> main() async {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Finance',
      'Cashew (James Kokoska)',
    ], await rootBundle.loadString('LICENSE'));
  });
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  // Atajo del iPhone (ej. Apple Pay): el formulario se abre lleno al entrar.
  registroPendiente = leerRegistroRapido(parametrosEnlace());
  limpiarEnlace();
  await migrarCarpetaAnterior();
  await moverDatosAlProyecto();
  final store = FinanzasStore();
  final nube = Nube(store: store);
  final actualizador = actualizadorApp = Actualizador(versionActual: versionApp);
  // Al cerrar la ventana, subir a la nube lo que falte.
  AppLifecycleListener(
    // En el teléfono (web) la app no "se cierra": se sube lo pendiente al ocultarla.
    onHide: () => nube.alCerrarApp(),
    onExitRequested: () async {
      // Con límite: sin internet no debe trabar el cierre (lo pendiente se sube la próxima vez).
      await nube.alCerrarApp().timeout(const Duration(seconds: 10), onTimeout: () {});
      // Si se descargó una versión nueva, se instala sola al cerrar.
      await actualizador.alCerrar();
      return AppExitResponse.exit;
    },
  );
  runApp(FinanzasApp(store: store, nube: nube));
  await nube.iniciar();
  actualizador.iniciar();
}

class FinanzasApp extends StatelessWidget {
  const FinanzasApp({super.key, required this.store, this.nube});

  final FinanzasStore store;

  /// Cuenta en la nube; sin ella (pruebas) se entra directo al panel.
  final Nube? nube;

  @override
  Widget build(BuildContext context) {
    final nube = this.nube;
    return ListenableBuilder(
      listenable: Listenable.merge([store, ?nube]),
      builder: (context, _) {
        iconoDeVentana(store.tema);
        return MaterialApp(
          title: nombreApp,
          debugShowCheckedModeBanner: false,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: temaDe(store.tema),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            // En la computadora no salen los textitos al pasar el mouse por encima.
            Widget app = mq.size.width < 720
                ? child!
                : TooltipTheme(
                    // El mouse nunca llega a esperar tanto; tocar o mantener presionado tampoco los abre.
                    data: TooltipTheme.of(context).copyWith(
                      waitDuration: const Duration(days: 365),
                      triggerMode: TooltipTriggerMode.manual,
                    ),
                    child: child!,
                  );
            // En el iPhone (web): respetar la muesca y la barra de inicio.
            if (kIsWeb) {
              final (arriba, abajo) = margenesNavegador();
              final p = mq.padding.copyWith(
                top: math.max(mq.padding.top, arriba),
                bottom: math.max(mq.padding.bottom, abajo),
              );
              app = MediaQuery(
                data: mq.copyWith(padding: p, viewPadding: p),
                child: app,
              );
            }
            return app;
          },
          home: nube == null
              ? PanelScreen(store: store)
              : switch (nube.estado) {
                  EstadoNube.iniciando => const _Cargando(),
                  EstadoNube.abriendo when nube.conCuenta => const _Cargando(
                    texto: 'Trayendo tus datos de la nube...',
                  ),
                  // Mientras se revisan el correo y la contraseña sigue la pantalla de inicio.
                  EstadoNube.sinSesion || EstadoNube.abriendo => LoginScreen(nube: nube),
                  EstadoNube.lista => PanelScreen(store: store, nube: nube),
                },
        );
      },
    );
  }
}

class _Cargando extends StatelessWidget {
  const _Cargando({this.texto});

  final String? texto;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(Paleta.tema.rutaIcono, width: 64, height: 64),
            const SizedBox(height: 20),
            const CircularProgressIndicator(),
            if (texto != null) ...[
              const SizedBox(height: 16),
              Text(texto!, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}
