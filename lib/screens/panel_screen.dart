import 'dart:io' show exit;

import 'package:flutter/material.dart';

import '../cashew/pila_paginas.dart';
import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../data/nube.dart';
import '../util/actualizar.dart';
import '../util/registro_rapido.dart';
import '../util/tema.dart';
import 'ahorros_page.dart';
import 'apuntes_page.dart';
import 'carga_datos_page.dart';
import 'configuracion_page.dart';
import 'escritorio/menu_lateral.dart';
import 'financiero_page.dart';
import 'inventario_page.dart';
import 'inicio_page.dart';
import 'movil/barra_movil.dart';
import 'movimientos_page.dart';
import 'pagos_cobros_page.dart';
import 'paginas.dart';
import 'presupuestos_page.dart';
import 'sobres_page.dart';

export 'paginas.dart';

/// Estructura principal. El teléfono y la computadora tienen cada uno su diseño:
/// - Teléfono (angosta): barra de abajo con 3 páginas elegidas, Inicio al centro y "Más".
/// - Computadora: menú lateral oscuro (solo íconos si la ventana es angosta).
class PanelScreen extends StatefulWidget {
  const PanelScreen({super.key, required this.store, this.nube});

  final FinanzasStore store;

  /// Cuenta en la nube (null en pruebas: sin la opción de cerrar sesión).
  final Nube? nube;

  @override
  State<PanelScreen> createState() => _PanelScreenState();
}

class _PanelScreenState extends State<PanelScreen> {
  Pagina _pagina = Pagina.inicio;

  /// Lo que eligió la persona con el logo del menú; null = automático según el ancho.
  bool? _plegadoElegido;

  final _pila = GlobalKey<PilaPaginasState>();

  /// Tocar en el menú la página en la que ya se está la lleva al principio.
  void _ir(Pagina p) {
    if (p == _pagina) {
      _pila.currentState?.reiniciar();
    } else {
      setState(() => _pagina = p);
    }
  }

  @override
  void initState() {
    super.initState();
    final pendiente = registroPendiente;
    if (pendiente == null) return;
    registroPendiente = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) abrirRegistroMovimiento(context, widget.store, borrador: pendiente);
    });
  }

  /// La página con el aviso de la nube arriba (sin internet, conflicto, reglas...).
  Widget _contenido() {
    final nube = widget.nube;
    if (nube == null) return _paginaActual();
    final actualizador = actualizadorApp;
    return Column(
      children: [
        if (actualizador != null)
          ListenableBuilder(
            listenable: actualizador,
            builder: (context, _) => AvisoActualizacion(actualizador: actualizador, nube: nube),
          ),
        ListenableBuilder(
          listenable: nube,
          builder: (context, _) =>
              AvisoNube(nube: nube, alConfigurar: () => _ir(Pagina.configuracion)),
        ),
        Expanded(child: _paginaActual()),
      ],
    );
  }

  /// "Más": en el teléfono, la hoja de abajo (con Editar barra); en la computadora, un
  /// cuadro con todas las páginas.
  void _abrirMas(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 720) {
      abrirHojaMas(context, widget.store, seleccion: _pagina, onSeleccion: _ir);
      return;
    }
    abrirVentana<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Todas las Páginas'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: GrillaPaginas(
              seleccion: _pagina,
              columnas: 4,
              onSeleccion: (p) {
                Navigator.pop(ctx);
                _ir(p);
              },
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  }

  Widget _paginaActual() => PilaPaginas(
    key: _pila,
    indice: _pagina.index,
    total: Pagina.values.length,
    pagina: (i) => _crearPagina(Pagina.values[i]),
  );

  Widget _crearPagina(Pagina p) {
    final s = widget.store;
    return switch (p) {
      Pagina.inicio => InicioPage(store: s, alIr: _ir, alMas: () => _abrirMas(context)),
      Pagina.movimientos => MovimientosPage(store: s),
      Pagina.cargaDatos => CargaDatosPage(store: s),
      Pagina.presupuestos => PresupuestosPage(store: s),
      Pagina.ahorros => AhorrosPage(store: s),
      Pagina.pagosCobros => PagosCobrosPage(store: s),
      Pagina.financiero => FinancieroPage(store: s),
      Pagina.sobres => SobresPage(store: s),
      Pagina.inventario => InventarioPage(store: s),
      Pagina.apuntes => ApuntesPage(store: s),
      Pagina.configuracion => ConfiguracionPage(store: s, nube: widget.nube),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        if (widget.store.cargando) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final ancho = MediaQuery.sizeOf(context).width;
        if (ancho < 720) {
          return Scaffold(
            backgroundColor: Paleta.fondo,
            body: SafeArea(bottom: false, child: _contenido()),
            bottomNavigationBar: BarraMovil(
              store: widget.store,
              seleccion: _pagina,
              onSeleccion: _ir,
              onMas: () => _abrirMas(context),
            ),
          );
        }
        return Scaffold(
          backgroundColor: Paleta.fondo,
          body: Row(
            children: [
              MenuLateral(
                store: widget.store,
                seleccion: _pagina,
                onSeleccion: _ir,
                compacto: _plegadoElegido ?? ancho < 1100,
                onAlternar: () =>
                    setState(() => _plegadoElegido = !(_plegadoElegido ?? ancho < 1100)),
              ),
              Expanded(child: _contenido()),
            ],
          ),
        );
      },
    );
  }
}

IconData iconoEstadoNube(Nube nube) {
  if (!nube.conCuenta) return Icons.computer_outlined;
  if (nube.sincronizando) return Icons.cloud_sync_outlined;
  if (nube.aviso != null) return Icons.cloud_off_outlined;
  return Icons.cloud_done_outlined;
}

/// Franja arriba de la página cuando la nube necesita atención.
class AvisoNube extends StatelessWidget {
  const AvisoNube({super.key, required this.nube, this.alConfigurar});

  final Nube nube;
  final VoidCallback? alConfigurar;

  @override
  Widget build(BuildContext context) {
    final aviso = nube.aviso;
    if (!nube.conCuenta || aviso == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: nube.conflicto ? cs.errorContainer : cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 16, 8),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Icon(nube.conflicto ? Icons.sync_problem : Icons.cloud_off_outlined, size: 20),
            Text(
              nube.conflicto
                  ? '$aviso ¿Con cuáles te quedás?'
                  : '$aviso Tus cambios se guardan en esta computadora.',
            ),
            if (nube.conflicto) ...[
              TextButton(onPressed: nube.usarLosDeLaNube, child: const Text('Los de la nube')),
              TextButton(
                onPressed: nube.usarLosDeAca,
                child: const Text('Los de esta computadora'),
              ),
            ] else ...[
              TextButton(
                onPressed: nube.sincronizando ? null : nube.sincronizarAhora,
                child: const Text('Reintentar'),
              ),
              if (nube.sinReglas && alConfigurar != null)
                TextButton(onPressed: alConfigurar, child: const Text('Ver cómo arreglarlo')),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Hay una versión nueva": se instala al tocar el botón o, si no, sola al cerrar la app.
class AvisoActualizacion extends StatefulWidget {
  const AvisoActualizacion({super.key, required this.actualizador, required this.nube});

  final Actualizador actualizador;
  final Nube nube;

  @override
  State<AvisoActualizacion> createState() => _AvisoActualizacionState();
}

class _AvisoActualizacionState extends State<AvisoActualizacion> {
  bool _instalando = false;

  Future<void> _actualizar() async {
    setState(() => _instalando = true);
    // Primero se suben los últimos cambios a la nube; luego se instala y se vuelve a abrir.
    await widget.nube.alCerrarApp().timeout(const Duration(seconds: 10), onTimeout: () {});
    await widget.actualizador.instalarYReiniciar();
    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    final version = widget.actualizador.lista;
    if (version == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 16, 8),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            const Icon(Icons.system_update_alt, size: 20),
            Text('Nueva versión de Finance: $version'),
            FilledButton.tonal(
              onPressed: _instalando ? null : _actualizar,
              child: Text(_instalando ? 'Actualizando...' : 'Actualizar ahora'),
            ),
          ],
        ),
      ),
    );
  }
}
