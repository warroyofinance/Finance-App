import 'package:flutter/material.dart';

import '../../data/finanzas_store.dart';
import '../../models/movimiento.dart';
import '../../models/financiero.dart';
import '../../util/formato.dart';
import '../../util/tema.dart';
import '../../util/texto.dart';
import '../asistente_page.dart';
import '../financiero/sobres_view.dart' show verSobre;
import '../inicio_page.dart' show abrirRegistroMovimiento;
import '../paginas.dart';
import 'inicio_comun.dart';
import '../../widgets/movimiento_detalle.dart';
import '../../widgets/tarjeta.dart';

/// Inicio de COMPUTADORA: saludo con buscador y avisos, saldo con accesos rápidos, gastos
/// del mes, sobres, movimientos recientes, próximos pagos y ahorros. Se registra con el botón
/// redondo de abajo a la derecha.
class InicioEscritorio extends StatelessWidget {
  const InicioEscritorio({super.key, required this.store, this.alIr, this.alMas});

  final FinanzasStore store;
  final ValueChanged<Pagina>? alIr;
  final VoidCallback? alMas;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final nombre = store.nombreUsuario;
    return LayoutBuilder(
      builder: (context, c) {
        final ancha = c.maxWidth >= 900;
        final saldo = _Saldo(
          store: store,
          hoy: hoy,
          acciones: [
            (Icons.add, 'Registrar', () => abrirRegistroMovimiento(context, store)),
            (Icons.receipt_outlined, 'Pagos', () => alIr?.call(Pagina.pagosCobros)),
            (
              Icons.auto_awesome_outlined,
              'IA',
              () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => AsistentePage(store: store))),
            ),
            (Icons.grid_view_rounded, 'Más', () => alMas?.call()),
          ],
        );
        final gastos = _Gastos(store: store, hoy: hoy, alIr: alIr);
        final recientes = _Recientes(store: store, hoy: hoy, alIr: alIr);
        final derecha = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ProximosPagos(store: store, hoy: hoy, alIr: alIr),
            const SizedBox(height: 20),
            _Ahorros(store: store, hoy: hoy, onTap: () => alIr?.call(Pagina.ahorros)),
          ],
        );
        final lista = ListView(
          padding: const EdgeInsets.fromLTRB(40, 28, 40, 104),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nombre.isEmpty ? saludo(hoy) : '${saludo(hoy)}, $nombre',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontSize: 30),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _Buscador(store: store, alIr: alIr),
                            const SizedBox(width: 10),
                            BotonAvisos(store: store, alIr: alIr, redondo: false),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (ancha)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 2, child: saldo),
                            const SizedBox(width: 20),
                            Expanded(child: gastos),
                          ],
                        ),
                      )
                    else ...[
                      saldo,
                      const SizedBox(height: 20),
                      gastos,
                    ],
                    const SizedBox(height: 20),
                    _Sobres(store: store, alIr: alIr),
                    const SizedBox(height: 20),
                    if (ancha)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 2, child: recientes),
                          const SizedBox(width: 20),
                          Expanded(child: derecha),
                        ],
                      )
                    else ...[
                      recientes,
                      const SizedBox(height: 20),
                      derecha,
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton(
            tooltip: 'Registrar movimiento',
            shape: const CircleBorder(),
            onPressed: () => abrirRegistroMovimiento(context, store),
            child: const Icon(Icons.add, size: 30),
          ),
          body: lista,
        );
      },
    );
  }
}

/// Tarjeta blanca con borde, como las del diseño.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child, this.padding = const EdgeInsets.fromLTRB(24, 20, 24, 20)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return CajaInteractiva(padding: padding, child: child);
  }
}

/// Título de tarjeta con su enlace a la derecha.
class _Titulo extends StatelessWidget {
  const _Titulo(this.texto, {this.enlace, this.onEnlace});

  final String texto;
  final String? enlace;
  final VoidCallback? onEnlace;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(texto, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        if (enlace != null)
          TextButton(
            onPressed: onEnlace,
            child: Text(enlace!, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}

class _Saldo extends StatelessWidget {
  const _Saldo({required this.store, required this.hoy, required this.acciones});

  final FinanzasStore store;
  final DateTime hoy;
  final List<(IconData, String, VoidCallback)> acciones;

  @override
  Widget build(BuildContext context) {
    final oculto = store.ocultarMontos;
    return CajaInteractiva(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 26),
      color: Paleta.actual.heroe,
      conBorde: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Saldo Disponible',
                  style: TextStyle(
                    fontSize: 15,
                    color: Paleta.actual.heroeTexto.withValues(alpha: 0.85),
                  ),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Paleta.actual.heroeTexto,
                  side: BorderSide(color: Paleta.actual.heroeTexto.withValues(alpha: 0.3)),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 36),
                ),
                onPressed: () => store.setOcultarMontos(!oculto),
                icon: Icon(
                  oculto ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 16,
                ),
                label: Text(
                  oculto ? 'Mostrar' : 'Ocultar',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 14,
            runSpacing: 8,
            children: [
              Text(
                visible(store, dinero(store.disponibleActual)),
                style: estiloMonto(48, color: Paleta.actual.heroeTexto),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Paleta.actual.heroeTexto.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  visible(store, cambioDelMes(store, hoy), oculto: '•••'),
                  style: TextStyle(
                    color: Paleta.actual.heroeTexto,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (icono, texto, accion) in acciones)
                _conAyuda(
                  null,
                  Material(
                    color: Paleta.actual.heroeTexto.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: accion,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 42),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icono, size: 17, color: Paleta.actual.heroeTexto),
                            const SizedBox(width: 8),
                            Text(
                              texto,
                              style: TextStyle(
                                color: Paleta.actual.heroeTexto,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _conAyuda(String? mensaje, Widget hijo) =>
    mensaje == null ? hijo : Tooltip(message: mensaje, child: hijo);

class _Gastos extends StatelessWidget {
  const _Gastos({required this.store, required this.hoy, this.alIr});

  final FinanzasStore store;
  final DateTime hoy;
  final ValueChanged<Pagina>? alIr;

  @override
  Widget build(BuildContext context) {
    final gastado = store.totalDelMes(hoy, TipoMovimiento.egreso);
    final presupuesto = store.presupuestoGastosDe(hoy);
    final cats = store.gastosPorCategoria(hoy).take(4).toList();
    return _Tarjeta(
      padding: const EdgeInsets.fromLTRB(24, 14, 16, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Titulo(
            enTitulo('Gastos de ${mesEnPalabras(hoy)}'),
            enlace: 'Presupuesto',
            onEnlace: () => alIr?.call(Pagina.presupuestos),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(visible(store, dinero(gastado)), style: estiloMonto(28)),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: BarraCategorias(
              partes: [for (final c in cats) c.value],
              base: presupuesto > 0 ? presupuesto : gastado,
            ),
          ),
          const SizedBox(height: 14),
          if (cats.isEmpty)
            Text(
              'Todavía no hay gastos este mes.',
              style: TextStyle(fontSize: 13, color: Paleta.textoSuave),
            ),
          for (var i = 0; i < cats.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, right: 8),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: coloresCategorias[i], shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(cats[i].key, style: const TextStyle(fontSize: 14))),
                  Text(
                    visible(store, dinero(cats[i].value), oculto: '•••'),
                    style: estiloMonto(14),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Recientes extends StatelessWidget {
  const _Recientes({required this.store, required this.hoy, this.alIr});

  final FinanzasStore store;
  final DateTime hoy;
  final ValueChanged<Pagina>? alIr;

  @override
  Widget build(BuildContext context) {
    final lista = store.recientes(6);
    return _Tarjeta(
      padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Titulo(
            'Movimientos Recientes',
            enlace: 'Ver todos',
            onEnlace: () => alIr?.call(Pagina.movimientos),
          ),
          if (lista.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Todavía no hay movimientos.',
                style: TextStyle(color: Paleta.textoSuave),
              ),
            ),
          for (final m in lista) _FilaMovimiento(store: store, m: m, hoy: hoy),
        ],
      ),
    );
  }
}

class _FilaMovimiento extends StatelessWidget {
  const _FilaMovimiento({required this.store, required this.m, required this.hoy});

  final FinanzasStore store;
  final Movimiento m;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final v = TipoVisual.de(m);
    final (monto, color) = montoMovimiento(store, m);
    final gris = TextStyle(fontSize: 14, color: Paleta.textoSuave);
    return InkWell(
      onTap: () => verMovimiento(context, store, m),
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Paleta.suave)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: v.fondo, borderRadius: BorderRadius.circular(14)),
              child: Icon(v.icono, size: 17, color: v.color),
            ),
            const SizedBox(width: 14),
            Expanded(
              flex: 20,
              child: Text(
                tituloMovimiento(m),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(flex: 12, child: Text(descripcionBreve(m), style: gris)),
            const SizedBox(width: 14),
            Expanded(flex: 8, child: Text(diaCorto(m.fecha, hoy), style: gris)),
            const SizedBox(width: 14),
            Text(
              monto,
              textAlign: TextAlign.right,
              style: estiloMonto(14, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProximosPagos extends StatelessWidget {
  const _ProximosPagos({required this.store, required this.hoy, this.alIr});

  final FinanzasStore store;
  final DateTime hoy;
  final ValueChanged<Pagina>? alIr;

  @override
  Widget build(BuildContext context) {
    final pagos = store.proximosPagos(hoy);
    return _Tarjeta(
      padding: const EdgeInsets.fromLTRB(22, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Titulo(
            'Próximos Pagos',
            enlace: 'Ver todos',
            onEnlace: () => alIr?.call(Pagina.pagosCobros),
          ),
          if (pagos.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No hay pagos pendientes.', style: TextStyle(color: Paleta.textoSuave)),
            ),
          for (final q in pagos)
            InkWell(
              onTap: () => pagarProximo(context, store, q, alIr: alIr),
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.only(top: 6, bottom: 6, right: 8),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Paleta.suave)),
                ),
                child: Row(
                  children: [
                    FechaEstado(fecha: q.fecha, color: vencimientoTexto(q.fecha, hoy).$2),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        q.concepto,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(visible(store, dinero(q.monto), oculto: '•••'), style: estiloMonto(14)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Ahorros extends StatelessWidget {
  const _Ahorros({required this.store, required this.hoy, this.onTap});

  final FinanzasStore store;
  final DateTime hoy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final conInteres = store.cuentasConInteres;
    return Interactiva(
      builder: (_) => Material(
        color: Paleta.actual.oscuro,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conInteres.isEmpty
                      ? 'Mis Ahorros'
                      : 'Ahorros en ${conInteres.map((g) => g.nombre).join(' y ')}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Paleta.actual.oscuroTexto,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  visible(store, dinero(store.ahorroActual + store.interesesGenerados)),
                  style: estiloMonto(28, color: Paleta.actual.oscuroTexto),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Mis sobres disponibles": cada sobre con su cuenta, lo que tiene y cuánto lleva de la meta.
class _Sobres extends StatelessWidget {
  const _Sobres({required this.store, this.alIr});

  final FinanzasStore store;
  final ValueChanged<Pagina>? alIr;

  @override
  Widget build(BuildContext context) {
    final sobres = [for (final c in store.cuentasConSobres) ...store.sobresDe(c.id)];
    final total = sobres.fold<double>(0, (s, x) => s + x.saldo);
    return _Tarjeta(
      padding: const EdgeInsets.fromLTRB(24, 12, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Mis Sobres Disponibles',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    Text(visible(store, dinero(total)), style: estiloMonto(16)),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => alIr?.call(Pagina.sobres),
                child: const Text('Ver sobres', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (sobres.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Todavía no tenés sobres.', style: TextStyle(color: Paleta.textoSuave)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: LayoutBuilder(
                builder: (context, c) {
                  final columnas = ((c.maxWidth + 12) / 192).floor().clamp(1, 8);
                  final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < sobres.length; i++)
                        SizedBox(
                          width: ancho,
                          child: _TarjetaSobre(store: store, sobre: sobres[i], indice: i),
                        ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaSobre extends StatelessWidget {
  const _TarjetaSobre({required this.store, required this.sobre, required this.indice});

  final FinanzasStore store;
  final Sobre sobre;
  final int indice;

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    final color = c.categorias[indice % c.categorias.length];
    final tinte = c.tintes[indice % c.tintes.length];
    final progreso = sobre.progreso;
    final meta = sobre.meta;
    return Interactiva(
      builder: (_) => Material(
        color: c.tarjeta2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: c.borde),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => verSobre(context, store, sobre.id),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tinte,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: sobre.emoji.isEmpty
                          ? Icon(Icons.mail_outline, size: 15, color: color)
                          : Text(sobre.emoji, style: const TextStyle(fontSize: 15)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sobre.nombre,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(visible(store, dinero(sobre.saldo), oculto: '•••••'), style: estiloMonto(19)),
                if (progreso != null && meta != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progreso,
                      minHeight: 5,
                      backgroundColor: c.suave,
                      color: color,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Buscador de movimientos y páginas.
class _Buscador extends StatelessWidget {
  const _Buscador({required this.store, this.alIr});

  final FinanzasStore store;
  final ValueChanged<Pagina>? alIr;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      height: 42,
      child: SearchAnchor(
        viewHintText: 'Buscar movimientos, páginas…',
        builder: (context, controlador) => Material(
          color: Paleta.tarjeta,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radioControl),
            side: BorderSide(color: Paleta.borde),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(radioControl),
            onTap: controlador.openView,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(Icons.search, size: 18, color: Paleta.textoSuave),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Buscar movimientos, páginas…',
                      style: TextStyle(fontSize: 14, color: Paleta.textoSuave),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        suggestionsBuilder: (context, controlador) {
          final q = controlador.text.trim().toLowerCase();
          if (q.isEmpty) return const <Widget>[];
          final paginas = Pagina.values.where((p) => p.nombre.toLowerCase().contains(q));
          final movs = store.todos
              .where(
                (m) =>
                    m.descripcion.toLowerCase().contains(q) ||
                    m.categoria.toLowerCase().contains(q),
              )
              .take(12);
          return [
            for (final p in paginas)
              ListTile(
                leading: Icon(p.icono, color: Paleta.acento),
                title: Text(p.nombre),
                onTap: () {
                  controlador.closeView(null);
                  alIr?.call(p);
                },
              ),
            for (final m in movs)
              ListTile(
                leading: Icon(TipoVisual.de(m).icono, color: TipoVisual.de(m).color),
                title: Text(tituloMovimiento(m)),
                trailing: Text(montoMovimiento(store, m).$1, style: estiloMonto(14)),
                onTap: () {
                  controlador.closeView(null);
                  verMovimiento(context, store, m);
                },
              ),
          ];
        },
      ),
    );
  }
}
