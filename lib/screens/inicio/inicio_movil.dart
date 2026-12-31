import 'package:flutter/material.dart';

import '../../data/finanzas_store.dart';
import '../../models/movimiento.dart';
import '../../util/formato.dart';
import '../../util/tema.dart';
import '../../util/texto.dart';
import '../../widgets/avatar_perfil.dart';
import '../asistente_page.dart';
import '../inicio_page.dart' show abrirRegistroMovimiento;
import '../paginas.dart';
import 'inicio_comun.dart';
import '../../widgets/movimiento_detalle.dart';
import '../../widgets/tarjeta.dart';

/// Inicio del TELÉFONO: saludo, saldo disponible, accesos rápidos, gastos del mes y
/// movimientos recientes.
class InicioMovil extends StatelessWidget {
  const InicioMovil({super.key, required this.store, this.alIr, this.alMas});

  final FinanzasStore store;
  final ValueChanged<Pagina>? alIr;
  final VoidCallback? alMas;

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final nombre = store.nombreUsuario;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        // Encabezado: foto (abre Configuración), saludo y avisos.
        Row(
          children: [
            Tooltip(
              message: 'Perfil y configuración',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: alIr == null ? null : () => alIr!(Pagina.configuracion),
                child: AvatarPerfil(
                  nombre: nombre.isEmpty ? 'Mi perfil' : nombre,
                  fotoBase64: store.fotoPerfil,
                  radio: 22,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    saludo(DateTime.now()),
                    style: TextStyle(fontSize: 13, color: Paleta.textoSuave),
                  ),
                  if (nombre.isNotEmpty)
                    Text(nombre, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            BotonAvisos(store: store, alIr: alIr),
          ],
        ),
        const SizedBox(height: 24),
        _Saldo(store: store, hoy: hoy),
        const SizedBox(height: 24),
        // Accesos rápidos.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Acceso(
              icono: Icons.add_circle_outline,
              texto: 'Registrar',
              ayuda: 'Registrar movimiento',
              onTap: () => abrirRegistroMovimiento(context, store),
            ),
            _Acceso(
              icono: Icons.receipt_outlined,
              texto: 'Pagos',
              onTap: alIr == null ? null : () => alIr!(Pagina.pagosCobros),
            ),
            _Acceso(
              icono: Icons.auto_awesome_outlined,
              texto: 'IA',
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => AsistentePage(store: store))),
            ),
            _Acceso(icono: Icons.grid_view_rounded, texto: 'Más', onTap: alMas),
          ],
        ),
        const SizedBox(height: 24),
        _GastosDelMes(store: store, hoy: hoy, alPresupuesto: () => alIr?.call(Pagina.presupuestos)),
        const SizedBox(height: 24),
        _Recientes(store: store, hoy: hoy, alVerTodo: () => alIr?.call(Pagina.movimientos)),
      ],
    );
  }
}

class _Saldo extends StatelessWidget {
  const _Saldo({required this.store, required this.hoy});

  final FinanzasStore store;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final oculto = store.ocultarMontos;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 14, 12, 20),
      decoration: BoxDecoration(
        color: Paleta.actual.heroe,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Saldo Disponible',
                  style: TextStyle(
                    fontSize: 14,
                    color: Paleta.actual.heroeTexto.withValues(alpha: 0.85),
                  ),
                ),
              ),
              IconButton(
                tooltip: oculto ? 'Mostrar saldo' : 'Ocultar saldo',
                onPressed: () => store.setOcultarMontos(!oculto),
                icon: Icon(
                  oculto ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: Paleta.actual.heroeTexto,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                visible(store, dinero(store.disponibleActual)),
                style: estiloMonto(36, color: Paleta.actual.heroeTexto),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
    );
  }
}

class _Acceso extends StatelessWidget {
  const _Acceso({required this.icono, required this.texto, this.onTap, this.ayuda});

  final IconData icono;
  final String texto;
  final VoidCallback? onTap;
  final String? ayuda;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tooltip(
        message: ayuda ?? '',
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Paleta.tarjeta,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Paleta.borde),
                ),
                child: Icon(icono, color: Paleta.acento, size: 23),
              ),
              const SizedBox(height: 8),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GastosDelMes extends StatelessWidget {
  const _GastosDelMes({required this.store, required this.hoy, this.alPresupuesto});

  final FinanzasStore store;
  final DateTime hoy;
  final VoidCallback? alPresupuesto;

  @override
  Widget build(BuildContext context) {
    final gastado = store.totalDelMes(hoy, TipoMovimiento.egreso);
    final presupuesto = store.presupuestoGastosDe(hoy);
    final cats = store.gastosPorCategoria(hoy).take(3).toList();
    return GestureDetector(
      onTap: alPresupuesto,
      child: CajaInteractiva(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              enTitulo('Gastos de ${mesEnPalabras(hoy)}'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            Text(visible(store, dinero(gastado)), style: estiloMonto(24)),
            const SizedBox(height: 14),
            BarraCategorias(
              partes: [for (final c in cats) c.value],
              base: presupuesto > 0 ? presupuesto : gastado,
            ),
            if (cats.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: i < cats.length
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: coloresCategorias[i],
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(cats[i].key, style: const TextStyle(fontSize: 13)),
                                ),
                              ],
                            )
                          : const SizedBox(),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Recientes extends StatelessWidget {
  const _Recientes({required this.store, required this.hoy, this.alVerTodo});

  final FinanzasStore store;
  final DateTime hoy;
  final VoidCallback? alVerTodo;

  @override
  Widget build(BuildContext context) {
    final recientes = store.recientes(4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Movimientos Recientes',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(onPressed: alVerTodo, child: const Text('Ver todo')),
          ],
        ),
        const SizedBox(height: 4),
        if (recientes.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Todavía no hay movimientos.', style: TextStyle(color: Paleta.textoSuave)),
          ),
        for (final m in recientes)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _FilaMovimiento(store: store, m: m, hoy: hoy),
          ),
      ],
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
    final titulo = tituloMovimiento(m);
    final (monto, color) = montoMovimiento(store, m);
    return Interactiva(
      builder: (_) => Material(
        color: Paleta.tarjeta,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Paleta.borde),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => verMovimiento(context, store, m),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Paleta.suave,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    titulo.isEmpty ? '?' : titulo.characters.first.toUpperCase(),
                    style: estiloMonto(14),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                      ),
                      if (descripcionBreve(m).isNotEmpty)
                        Text(
                          descripcionBreve(m),
                          style: TextStyle(fontSize: 13, color: Paleta.textoSuave),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(monto, style: estiloMonto(15, color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
