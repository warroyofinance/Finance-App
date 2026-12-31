import 'package:flutter/material.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../models/ahorro.dart';
import '../models/movimiento.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import '../util/ortografia.dart';
import '../widgets/campos.dart';
import '../widgets/encabezado_pagina.dart';
import '../widgets/retenido.dart';
import '../widgets/tarjeta_dato.dart';
import '../widgets/boton_mas.dart';
import '../widgets/tarjeta.dart';

const colorAhorro = Color(0xFF2563EB);
const colorInversion = Color(0xFF7C3AED);
const colorIntereses = Color(0xFF0891B2);

Color colorTipoCuenta(TipoCuenta t) => switch (t) {
  TipoCuenta.ahorro => colorAhorro,
  TipoCuenta.inversion => colorInversion,
  TipoCuenta.intereses => colorIntereses,
};

IconData iconoTipoCuenta(TipoCuenta t) => switch (t) {
  TipoCuenta.ahorro => Icons.savings_outlined,
  TipoCuenta.inversion => Icons.trending_up,
  TipoCuenta.intereses => Icons.percent,
};

String nombreTipoCuenta(TipoCuenta t) => switch (t) {
  TipoCuenta.ahorro => 'Ahorro',
  TipoCuenta.inversion => 'Inversión',
  TipoCuenta.intereses => 'Cuenta con intereses',
};

/// Ahorros: principales (ej. "Ahorros personales") que se abren para manejar sus subcuentas
/// (ej. "Motocicleta", "Emergencia"). También inversiones y cuentas con intereses
/// (ej. Multimoney), donde pueden estar guardados los ahorros.
class AhorrosPage extends StatefulWidget {
  const AhorrosPage({super.key, required this.store});

  final FinanzasStore store;

  @override
  State<AhorrosPage> createState() => _AhorrosPageState();
}

class _AhorrosPageState extends State<AhorrosPage> {
  String? _abierto;

  FinanzasStore get store => widget.store;

  @override
  Widget build(BuildContext context) {
    final grupo = _abierto == null ? null : store.grupo(_abierto!);
    if (grupo != null) {
      return _DetalleGrupo(
        store: store,
        grupo: grupo,
        alVolver: () => setState(() => _abierto = null),
        alAbrir: (id) => setState(() => _abierto = id),
      );
    }
    return _Resumen(store: store, alAbrir: (id) => setState(() => _abierto = id));
  }
}

// ───────────────────────────── Vista general ─────────────────────────────

class _Resumen extends StatelessWidget {
  const _Resumen({required this.store, required this.alAbrir});

  final FinanzasStore store;
  final ValueChanged<String> alAbrir;

  @override
  Widget build(BuildContext context) {
    final grupos = store.grupos;
    final hayIntereses = store.cuentasConInteres.isNotEmpty;
    final hayInversiones = grupos.any((g) => g.tipo == TipoCuenta.inversion);
    return ConBotonMas(
      tooltip: 'Nuevo principal',
      onPressed: () async {
        final nuevo = await abrirFormulario<String>(
          context: context,
          builder: (_) => _GrupoDialog(store: store),
        );
        if (nuevo != null) alAbrir(nuevo);
      },
      child: Column(
        children: [
          EncabezadoPagina(
            titulo: 'Ahorros',
            subtitulo: 'Dinero retenido: no es gasto, sigue siendo tuyo',
            store: store,
            conMes: false,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 96),
              children: [
                FilaTarjetas(
                  anchoMinimo: 190,
                  children: [
                    TarjetaDato(
                      titulo: 'Ahorrado',
                      valor: dinero(store.totalAhorros(TipoCuenta.ahorro)),
                      icono: Icons.savings_outlined,
                      color: colorAhorro,
                      detalle: 'Retenido en tus ahorros',
                    ),
                    if (hayIntereses)
                      TarjetaDato(
                        titulo: 'Intereses Generados',
                        valor: dinero(store.interesesCerrados + store.interesesAcumuladosAbiertos),
                        icono: Icons.percent,
                        color: colorIntereses,
                        detalle:
                            'Cerrados ${dinero(store.interesesCerrados)} · '
                            'este mes ${dinero(store.interesesAcumuladosAbiertos)}',
                      ),
                    if (hayInversiones)
                      TarjetaDato(
                        titulo: 'Invertido',
                        valor: dinero(store.totalAhorros(TipoCuenta.inversion)),
                        icono: Icons.trending_up,
                        color: colorInversion,
                      ),
                    TarjetaDato(
                      titulo: 'Disponible para Aportar',
                      valor: dinero(store.disponible),
                      icono: Icons.account_balance_wallet_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (grupos.isEmpty)
                  const Vacio(
                    icono: Icons.savings_outlined,
                    titulo: 'Todavía no tenés ahorros',
                    detalle:
                        'Creá un principal (ej. "Ahorros personales") y dentro sus subcuentas '
                        '(ej. "Motocicleta", "Emergencia"). Si tus ahorros están en una cuenta '
                        'que genera intereses (ej. Multimoney), creala también.',
                  )
                else
                  for (final t in TipoCuenta.values)
                    if (grupos.any((g) => g.tipo == t)) ...[
                      TituloSeccion(switch (t) {
                        TipoCuenta.ahorro => 'Mis ahorros',
                        TipoCuenta.inversion => 'Inversiones',
                        TipoCuenta.intereses => 'Cuentas que generan intereses',
                      }),
                      LayoutBuilder(
                        builder: (context, c) {
                          final columnas = (c.maxWidth / 340).floor().clamp(1, 3);
                          final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final g in grupos.where((g) => g.tipo == t))
                                SizedBox(
                                  width: ancho,
                                  child: _TarjetaGrupo(
                                    store: store,
                                    grupo: g,
                                    onTap: () => alAbrir(g.id),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaGrupo extends StatelessWidget {
  const _TarjetaGrupo({required this.store, required this.grupo, required this.onTap});

  final FinanzasStore store;
  final GrupoAhorro grupo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final color = colorTipoCuenta(grupo.tipo);
    final esIntereses = grupo.tipo == TipoCuenta.intereses;
    final cuentas = store.cuentasDe(grupo.id)..sort((a, b) => b.saldo.compareTo(a.saldo));
    final filas = <(String, double)>[
      if (esIntereses)
        for (final c in store.subcuentasGuardadasEn(grupo.id)) (c.nombre, c.saldo),
      for (final c in cuentas) (c.nombre, c.saldo),
    ];

    return Tarjeta(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.1),
                    child: Icon(iconoTipoCuenta(grupo.tipo), color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      grupo.nombre,
                      style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: tema.colorScheme.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                dinero(
                  esIntereses ? store.capitalCuentaInteres(grupo.id) : store.totalGrupo(grupo.id),
                ),
                style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (filas.isEmpty)
                Text(
                  esIntereses
                      ? 'Todavía no hay ahorros guardados aquí.'
                      : 'Sin subcuentas todavía. Abrilo para agregar.',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                for (final (nombre, monto) in filas)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(nombre, style: tema.textTheme.bodyMedium)),
                        Text(dinero(monto), style: tema.textTheme.bodyMedium),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Detalle del principal ─────────────────────────────

class _DetalleGrupo extends StatelessWidget {
  const _DetalleGrupo({
    required this.store,
    required this.grupo,
    required this.alVolver,
    required this.alAbrir,
  });

  final FinanzasStore store;
  final GrupoAhorro grupo;
  final VoidCallback alVolver;
  final ValueChanged<String> alAbrir;

  @override
  Widget build(BuildContext context) {
    final color = colorTipoCuenta(grupo.tipo);
    final esIntereses = grupo.tipo == TipoCuenta.intereses;
    final cuentas = store.cuentasDe(grupo.id)..sort((a, b) => b.saldo.compareTo(a.saldo));
    final aportado = cuentas.fold<double>(0, (s, c) => s + c.totalAportado);
    final rendimiento = cuentas.fold<double>(0, (s, c) => s + c.rendimientoTotal);
    final guardadoEn = grupo.grupoInteresId == null ? null : store.grupo(grupo.grupoInteresId!);

    return ConBotonMas(
      tooltip: 'Nueva subcuenta',
      onPressed: () => abrirFormulario<void>(
        context: context,
        builder: (_) => _CuentaDialog(store: store, grupo: grupo),
      ),
      child: Column(
        children: [
          EncabezadoPagina(
            titulo: grupo.nombre,
            subtitulo: [
              nombreTipoCuenta(grupo.tipo),
              if (guardadoEn != null) 'guardado en ${guardadoEn.nombre}',
              if (grupo.nota.isNotEmpty) grupo.nota,
            ].join(' · '),
            store: store,
            conMes: false,
            alVolver: alVolver,
            accion: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MenuEditarEliminar(
                  onEditar: () => abrirFormulario<void>(
                    context: context,
                    builder: (_) => _GrupoDialog(store: store, existente: grupo),
                  ),
                  onEliminar: () async {
                    if (await confirmar(
                      context,
                      titulo: 'Eliminar ${grupo.nombre}',
                      mensaje:
                          'Se eliminan sus ${cuentas.length} subcuentas con todo su historial. '
                          'Lo que había retenido vuelve a contar como disponible.',
                    )) {
                      alVolver();
                      await store.eliminarGrupo(grupo.id);
                    }
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 96),
              children: [
                if (esIntereses) ...[
                  _PanelIntereses(store: store, grupo: grupo, alAbrir: alAbrir),
                  const SizedBox(height: 20),
                ] else ...[
                  FilaTarjetas(
                    anchoMinimo: 180,
                    children: [
                      TarjetaDato(
                        titulo: 'Total',
                        valor: dinero(store.totalGrupo(grupo.id)),
                        icono: iconoTipoCuenta(grupo.tipo),
                        color: color,
                      ),
                      TarjetaDato(
                        titulo: 'Aportado',
                        valor: dinero(aportado),
                        icono: Icons.input,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      if (grupo.tipo == TipoCuenta.inversion)
                        TarjetaDato(
                          titulo: 'Ganancia / Pérdida',
                          valor: '${rendimiento >= 0 ? '+' : ''}${dinero(rendimiento)}',
                          icono: Icons.auto_graph,
                          color: rendimiento >= 0 ? colorIngreso : colorEgreso,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
                TituloSeccion(esIntereses ? 'Subcuentas propias' : 'Subcuentas'),
                if (cuentas.isEmpty)
                  Vacio(
                    icono: iconoTipoCuenta(grupo.tipo),
                    titulo: esIntereses ? 'Sin subcuentas propias' : 'Agregá la primera subcuenta',
                    detalle: switch (grupo.tipo) {
                      TipoCuenta.ahorro => 'Por ejemplo: "Motocicleta", "Emergencia".',
                      TipoCuenta.inversion => 'Por ejemplo: "Certificado a plazo", "Fondo".',
                      TipoCuenta.intereses =>
                        'Normalmente no hace falta: tus ahorros se guardan aquí eligiendo esta '
                            'cuenta en "Guardado en" al editar cada principal de ahorro.',
                    },
                  )
                else
                  LayoutBuilder(
                    builder: (context, c) {
                      final columnas = c.maxWidth >= 1000 ? 2 : 1;
                      final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final cuenta in cuentas)
                            SizedBox(
                              width: ancho,
                              child: _TarjetaCuenta(store: store, grupo: grupo, cuenta: cuenta),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Panel de una cuenta con intereses: capital (los ahorros guardados en ella),
/// intereses acumulados del mes, cierres y su historial.
class _PanelIntereses extends StatelessWidget {
  const _PanelIntereses({required this.store, required this.grupo, required this.alAbrir});

  final FinanzasStore store;
  final GrupoAhorro grupo;
  final ValueChanged<String> alAbrir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final abierto = grupo.interesAbierto;
    final capital = store.capitalCuentaInteres(grupo.id);
    final guardados = store.subcuentasGuardadasEn(grupo.id);
    final estimado = grupo.tasaAnual == null ? null : capital * grupo.tasaAnual! / 100 / 12;
    final historial = [...grupo.intereses]..sort((a, b) => b.mes.compareTo(a.mes));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilaTarjetas(
          anchoMinimo: 180,
          children: [
            TarjetaDato(
              titulo: 'Capital',
              valor: dinero(capital),
              icono: Icons.account_balance_outlined,
              color: colorIntereses,
              detalle: 'Ahorros guardados aquí',
            ),
            TarjetaDato(
              titulo: 'Acumulado Este Mes',
              valor: dinero(abierto?.monto ?? 0),
              icono: Icons.trending_up,
              color: colorIngreso,
              detalle: abierto == null
                  ? 'Sin registrar todavía'
                  : 'Al ${fechaCorta(abierto.actualizado)} · ${nombreMes(abierto.fechaMes).toLowerCase()}',
            ),
            TarjetaDato(
              titulo: 'Intereses Cerrados',
              valor: dinero(grupo.interesCerrado),
              icono: Icons.lock_outline,
              color: tema.colorScheme.primary,
              detalle: '${grupo.intereses.where((i) => i.cerrado).length} meses cerrados',
            ),
            TarjetaDato(
              titulo: 'Total Generado',
              valor: dinero(grupo.interesTotal),
              icono: Icons.percent,
              color: colorIntereses,
              detalle: estimado == null
                  ? 'Cerrados + acumulado'
                  : '≈ ${dinero(estimado)}/mes al ${grupo.tasaAnual}% anual',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => abrirFormulario<void>(
                context: context,
                builder: (_) => _InteresDialog(store: store, grupo: grupo, cerrar: false),
              ),
              icon: const Icon(Icons.update, size: 18),
              label: const Text('Actualizar acumulado'),
            ),
            OutlinedButton.icon(
              onPressed: () => abrirFormulario<void>(
                context: context,
                builder: (_) => _InteresDialog(store: store, grupo: grupo, cerrar: true),
              ),
              icon: const Icon(Icons.lock_outline, size: 18),
              label: const Text('Cerrar mes'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        TituloSeccion(
          'Ahorros guardados en esta cuenta',
          accion: OutlinedButton.icon(
            onPressed: () => abrirFormulario<void>(
              context: context,
              builder: (_) => _ElegirGuardadosDialog(store: store, grupo: grupo),
            ),
            icon: const Icon(Icons.checklist, size: 18),
            label: const Text('Elegir ahorros'),
          ),
        ),
        Tarjeta(
          margin: EdgeInsets.zero,
          child: guardados.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Todavía no elegiste qué ahorros están guardados en ${grupo.nombre}. Tocá '
                    '"Elegir ahorros" y marcá las subcuentas cuyo dinero tenés aquí: su saldo '
                    'se suma al capital de ${grupo.nombre}.',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final c in guardados)
                      ListTile(
                        leading: const Icon(Icons.savings_outlined, color: colorAhorro),
                        title: Text(c.nombre),
                        trailing: Text(
                          dinero(c.saldo),
                          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        onTap: () => alAbrir(c.grupoId),
                      ),
                  ],
                ),
        ),
        if (historial.isNotEmpty) ...[
          const SizedBox(height: 20),
          const TituloSeccion('Historial de Intereses'),
          Tarjeta(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final i in historial)
                  ListTile(
                    leading: Icon(
                      i.cerrado ? Icons.lock_outline : Icons.hourglass_top,
                      color: i.cerrado ? tema.colorScheme.primary : colorIngreso,
                    ),
                    title: Text(nombreMes(i.fechaMes)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '+${dinero(i.monto)}',
                          style: tema.textTheme.titleSmall?.copyWith(
                            color: colorIngreso,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        MenuEditarEliminar(
                          onEditar: () => abrirFormulario<void>(
                            context: context,
                            builder: (_) => _InteresDialog(
                              store: store,
                              grupo: grupo,
                              cerrar: i.cerrado,
                              existente: i,
                            ),
                          ),
                          onEliminar: () async {
                            if (await confirmar(
                              context,
                              titulo: 'Eliminar Intereses',
                              mensaje: '¿Eliminar los intereses de ${nombreMes(i.fechaMes)}?',
                            )) {
                              await store.eliminarInteresMes(grupo.id, i.mes);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _InteresDialog extends StatefulWidget {
  const _InteresDialog({
    required this.store,
    required this.grupo,
    required this.cerrar,
    this.existente,
  });

  final FinanzasStore store;
  final GrupoAhorro grupo;

  /// true = cierre del mes (monto final); false = actualizar el acumulado del mes abierto.
  final bool cerrar;
  final InteresMes? existente;

  @override
  State<_InteresDialog> createState() => _InteresDialogState();
}

class _InteresDialogState extends State<_InteresDialog> {
  final _form = GlobalKey<FormState>();
  late final InteresMes? _base = widget.existente ?? widget.grupo.interesAbierto;
  late final _monto = TextEditingController(text: textoMonto(_base?.monto));
  late DateTime _fecha = widget.existente?.actualizado ?? hoySinHora();

  /// Mes al que corresponde: el del registro que se edita, el mes abierto, o el anterior
  /// al actual si se está cerrando sin acumulado (el cierre suele hacerse al empezar el mes).
  late DateTime _mes =
      _base?.fechaMes ??
      (widget.cerrar
          ? DateTime(DateTime.now().year, DateTime.now().month - 1)
          : DateTime(DateTime.now().year, DateTime.now().month));

  @override
  void dispose() {
    _monto.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final monto = leerMonto(_monto.text) ?? 0;
    final s = widget.store;
    if (widget.existente != null && widget.existente!.mes != claveMes(_mes)) {
      await s.eliminarInteresMes(widget.grupo.id, widget.existente!.mes);
    }
    if (widget.cerrar) {
      await s.cerrarMesInteres(widget.grupo.id, mes: claveMes(_mes), monto: monto, fecha: _fecha);
    } else if (widget.existente != null) {
      await s.eliminarInteresMes(widget.grupo.id, widget.existente!.mes);
      await s.actualizarInteresAcumulado(widget.grupo.id, monto: monto, fecha: _fecha);
    } else {
      await s.actualizarInteresAcumulado(widget.grupo.id, monto: monto, fecha: _fecha);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return DialogoFormulario(
      titulo: widget.cerrar
          ? 'Cerrar ${nombreMes(_mes).toLowerCase()}'
          : 'Intereses acumulados de ${nombreMes(_mes).toLowerCase()}',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.cerrar
                  ? 'Anotá el monto final de intereses que te dieron ese mes. '
                        'Después se empieza a acumular el mes siguiente desde cero.'
                  : 'Anotá cuánto llevás acumulado a la fecha (lo que muestra la app de tu '
                        'banco). Lo podés actualizar cuantas veces quieras durante el mes.',
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (widget.cerrar) ...[
              Row(
                children: [
                  IconButton.outlined(
                    tooltip: 'Mes anterior',
                    onPressed: () => setState(() => _mes = DateTime(_mes.year, _mes.month - 1)),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      nombreMes(_mes),
                      textAlign: TextAlign.center,
                      style: tema.textTheme.titleSmall,
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: 'Mes siguiente',
                    onPressed: () => setState(() => _mes = DateTime(_mes.year, _mes.month + 1)),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            CampoMonto(
              controller: _monto,
              etiqueta: widget.cerrar ? 'Intereses del mes' : 'Acumulado a la fecha',
              autofocus: true,
              onSubmitted: _guardar,
            ),
            const SizedBox(height: 16),
            CampoFecha(
              etiqueta: widget.cerrar ? 'Fecha de cierre' : 'Al día',
              fecha: _fecha,
              onCambio: (f) => setState(() => _fecha = f),
            ),
            BotonesFormulario(
              textoGuardar: widget.cerrar ? 'Cerrar mes' : 'Guardar',
              onGuardar: _guardar,
              onCancelar: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaCuenta extends StatelessWidget {
  const _TarjetaCuenta({required this.store, required this.grupo, required this.cuenta});

  final FinanzasStore store;
  final GrupoAhorro grupo;
  final CuentaAhorro cuenta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final color = colorTipoCuenta(grupo.tipo);
    final meta = cuenta.meta;
    final pendienteReintegro = [
      for (final m in cuenta.movimientos)
        if (m.tipo == TipoMovAhorro.retiro && m.pagoCobroId != null)
          ?store.pagoCobro(m.pagoCobroId!),
    ].fold<double>(0, (s, p) => s + p.pendiente);
    return Tarjeta(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    cuenta.nombre,
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                MenuEditarEliminar(
                  onEditar: () => abrirFormulario<void>(
                    context: context,
                    builder: (_) => _CuentaDialog(store: store, grupo: grupo, existente: cuenta),
                  ),
                  onEliminar: () async {
                    if (await confirmar(
                      context,
                      titulo: 'Eliminar Subcuenta',
                      mensaje:
                          '¿Eliminar "${cuenta.nombre}" y su historial? '
                          'Lo que tenía retenido vuelve a contar como disponible.',
                    )) {
                      await store.eliminarCuenta(cuenta.id);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              dinero(cuenta.saldo),
              style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              [
                'Aportado ${dinero(cuenta.totalAportado)}',
                if (cuenta.rendimientoTotal != 0)
                  'Rendimiento ${cuenta.rendimientoTotal >= 0 ? '+' : ''}${dinero(cuenta.rendimientoTotal)}',
              ].join(' · '),
              style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            if (pendienteReintegro > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Pendiente de reintegrar: ${dinero(pendienteReintegro)}',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: colorEgreso,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (meta != null && meta > 0) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BarraProgreso(valor: cuenta.saldo / meta, color: color),
                    const SizedBox(height: 6),
                    Text(
                      cuenta.saldo >= meta
                          ? '¡Meta de ${dinero(meta)} alcanzada!'
                          : '${(cuenta.saldo / meta * 100).round()}% de la meta de ${dinero(meta)} · '
                                'faltan ${dinero(meta - cuenta.saldo)}',
                      style: tema.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => abrirFormulario<void>(
                    context: context,
                    builder: (_) => _AportarDialog(store: store, cuenta: cuenta),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Aportar'),
                ),
                OutlinedButton.icon(
                  onPressed: cuenta.saldo > 0
                      ? () => abrirFormulario<void>(
                          context: context,
                          builder: (_) => _RetirarDialog(store: store, cuenta: cuenta),
                        )
                      : null,
                  icon: const Icon(Icons.remove, size: 18),
                  label: const Text('Retirar'),
                ),
                if (grupo.tipo == TipoCuenta.inversion)
                  OutlinedButton.icon(
                    onPressed: () => dialogoMovRetenido(
                      context,
                      nombre: cuenta.nombre,
                      saldo: cuenta.saldo,
                      disponible: store.disponible,
                      accion: AccionRetenido.actualizarValor,
                      onGuardar: (m) => store.agregarMovAhorro(cuenta.id, m),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Actualizar valor'),
                  ),
              ],
            ),
            HistorialRetenido(
              movimientos: cuenta.movimientos,
              onEliminar: (m) => store.eliminarMovAhorro(cuenta.id, m.id),
              onEditar: (m) => store.actualizarMovAhorro(cuenta.id, m),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Aportar y retirar ─────────────────────────────

/// Aportar a una subcuenta: del disponible (queda retenido) o desde otro ahorro.
class _AportarDialog extends StatefulWidget {
  const _AportarDialog({required this.store, required this.cuenta});

  final FinanzasStore store;
  final CuentaAhorro cuenta;

  @override
  State<_AportarDialog> createState() => _AportarDialogState();
}

class _AportarDialogState extends State<_AportarDialog> {
  final _form = GlobalKey<FormState>();
  final _monto = TextEditingController();
  final _nota = TextEditingController();
  DateTime _fecha = hoySinHora();

  /// null = del disponible; si no, la subcuenta de donde sale.
  String? _desde;

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final monto = leerMonto(_monto.text)!;
    final s = widget.store;
    if (_desde == null) {
      await s.agregarMovAhorro(
        widget.cuenta.id,
        MovAhorro(
          id: nuevoId(),
          tipo: TipoMovAhorro.aporte,
          monto: monto,
          fecha: _fecha,
          nota: _nota.text.trim(),
        ),
      );
    } else {
      await s.transferirEntreAhorros(
        desdeId: _desde!,
        haciaId: widget.cuenta.id,
        monto: monto,
        fecha: _fecha,
        nota: _nota.text.trim(),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final otros = s.todasLasSubcuentas.where((x) => x.$2.id != widget.cuenta.id).toList();
    final desde = _desde == null ? null : s.cuenta(_desde!);
    return DialogoFormulario(
      titulo: 'Aportar a ${widget.cuenta.nombre}',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String?>(
              initialValue: _desde,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '¿De Dónde Sale el Dinero?'),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text('Del disponible (${dinero(s.disponible)})'),
                ),
                for (final (g, c) in otros)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text('De otro ahorro: ${g.nombre} › ${c.nombre} (${dinero(c.saldo)})'),
                  ),
              ],
              onChanged: (v) => setState(() => _desde = v),
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _monto,
              etiqueta: 'Monto a aportar',
              autofocus: true,
              maximo: desde?.saldo,
              onSubmitted: _guardar,
            ),
            const SizedBox(height: 16),
            CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nota,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(labelText: 'Nota (Opcional)'),
            ),
            BotonesFormulario(
              textoGuardar: 'Aportar',
              onGuardar: _guardar,
              onCancelar: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Retirar de una subcuenta. Si hay que devolverlo, se marca "pendiente por reintegrar":
/// queda un pago pendiente en Pagos y Cobros, y sus abonos vuelven a este ahorro.
class _RetirarDialog extends StatefulWidget {
  const _RetirarDialog({required this.store, required this.cuenta});

  final FinanzasStore store;
  final CuentaAhorro cuenta;

  @override
  State<_RetirarDialog> createState() => _RetirarDialogState();
}

class _RetirarDialogState extends State<_RetirarDialog> {
  final _form = GlobalKey<FormState>();
  final _monto = TextEditingController();
  final _nota = TextEditingController();
  DateTime _fecha = hoySinHora();
  bool _porReintegrar = false;
  bool _sinVencimiento = false;
  DateTime _vencimiento = DateTime(
    DateTime.now().year,
    DateTime.now().month + 1,
    DateTime.now().day,
  );

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final monto = leerMonto(_monto.text)!;
    final s = widget.store;
    if (_porReintegrar) {
      await s.retirarConReintegro(
        widget.cuenta.id,
        monto: monto,
        fecha: _fecha,
        vencimiento: _vencimiento,
        sinVencimiento: _sinVencimiento,
        nota: _nota.text.trim(),
      );
    } else {
      await s.agregarMovAhorro(
        widget.cuenta.id,
        MovAhorro(
          id: nuevoId(),
          tipo: TipoMovAhorro.retiro,
          monto: monto,
          fecha: _fecha,
          nota: _nota.text.trim(),
        ),
      );
    }
    if (!mounted) return;
    Navigator.pop(context);
    if (_porReintegrar) {
      avisar(context, 'Retiro registrado. El reintegro quedó en Pagos y Cobros → Pagos pendientes');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return DialogoFormulario(
      titulo: 'Retirar de ${widget.cuenta.nombre}',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Deja de estar retenido y vuelve a tu disponible. '
              'Saldo del ahorro: ${dinero(widget.cuenta.saldo)}.',
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            CampoMonto(
              controller: _monto,
              etiqueta: 'Monto a retirar',
              autofocus: true,
              maximo: widget.cuenta.saldo,
              onSubmitted: _guardar,
            ),
            const SizedBox(height: 16),
            CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nota,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(
                labelText: 'Nota (Opcional)',
                hintText: 'Ej: Para pagar el marchamo',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _porReintegrar,
              onChanged: (v) => setState(() => _porReintegrar = v),
              title: const Text('Pendiente por Reintegrar'),
            ),
            if (_porReintegrar) ...[
              const SizedBox(height: 8),
              CampoVencimiento(
                etiqueta: 'Reintegrar a más tardar',
                fecha: _vencimiento,
                indefinido: _sinVencimiento,
                onFecha: (f) => setState(() => _vencimiento = f),
                onIndefinido: (v) => setState(() => _sinVencimiento = v),
              ),
            ],
            BotonesFormulario(
              textoGuardar: 'Retirar',
              onGuardar: _guardar,
              onCancelar: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Diálogos de principal y subcuenta ─────────────────────────────

/// Crea o edita un principal. Al crear devuelve su id (para abrirlo).
class _GrupoDialog extends StatefulWidget {
  const _GrupoDialog({required this.store, this.existente});

  final FinanzasStore store;
  final GrupoAhorro? existente;

  @override
  State<_GrupoDialog> createState() => _GrupoDialogState();
}

class _GrupoDialogState extends State<_GrupoDialog> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.existente?.nombre ?? '');
  late final _nota = TextEditingController(text: widget.existente?.nota ?? '');
  late final _tasa = TextEditingController(text: widget.existente?.tasaAnual?.toString() ?? '');
  late TipoCuenta _tipo = widget.existente?.tipo ?? TipoCuenta.ahorro;
  late String? _guardadoEn = widget.existente?.grupoInteresId;

  @override
  void dispose() {
    _nombre.dispose();
    _nota.dispose();
    _tasa.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final e = widget.existente;
    final id = e?.id ?? nuevoId();
    final tasa = double.tryParse(_tasa.text.replaceAll(',', '.'));
    await widget.store.guardarGrupo(
      GrupoAhorro(
        id: id,
        nombre: _nombre.text.trim(),
        tipo: _tipo,
        nota: _nota.text.trim(),
        tasaAnual: _tipo == TipoCuenta.intereses && tasa != null && tasa > 0 ? tasa : null,
        grupoInteresId: _tipo == TipoCuenta.intereses ? null : _guardadoEn,
        intereses: e?.intereses,
      ),
    );
    if (mounted) Navigator.pop(context, e == null ? id : null);
  }

  @override
  Widget build(BuildContext context) {
    final cuentasInteres = widget.store.cuentasConInteres
        .where((g) => g.id != widget.existente?.id)
        .toList();
    return DialogoFormulario(
      titulo: widget.existente == null ? 'Nuevo principal' : 'Editar principal',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tipo', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<TipoCuenta>(
              segments: [
                for (final t in TipoCuenta.values)
                  ButtonSegment(
                    value: t,
                    label: Text(switch (t) {
                      TipoCuenta.ahorro => 'Ahorro',
                      TipoCuenta.inversion => 'Inversión',
                      TipoCuenta.intereses => 'Con intereses',
                    }),
                    icon: Icon(iconoTipoCuenta(t)),
                  ),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => setState(() => _tipo = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nombre,
              autofocus: true,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: InputDecoration(
                labelText: 'Nombre',
                hintText: switch (_tipo) {
                  TipoCuenta.ahorro => 'Ej: Ahorros personales',
                  TipoCuenta.inversion => 'Ej: Fondos de inversión',
                  TipoCuenta.intereses => 'Ej: Multimoney',
                },
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
            ),
            if (_tipo == TipoCuenta.intereses) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _tasa,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Tasa de Interés Anual (Opcional)',
                  suffixText: '%',
                ),
              ),
            ] else if (cuentasInteres.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _guardadoEn,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Guardado en'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('En ninguna en particular')),
                  for (final g in cuentasInteres)
                    DropdownMenuItem(value: g.id, child: Text(g.nombre)),
                ],
                onChanged: (v) => setState(() => _guardadoEn = v),
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _nota,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: const InputDecoration(
                labelText: 'Descripción (Opcional)',
                hintText: 'Ej: banco, plataforma o para qué es',
              ),
            ),
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

/// Marcar qué subcuentas (de cualquier principal) tienen su dinero en esta cuenta con intereses.
class _ElegirGuardadosDialog extends StatefulWidget {
  const _ElegirGuardadosDialog({required this.store, required this.grupo});

  final FinanzasStore store;
  final GrupoAhorro grupo;

  @override
  State<_ElegirGuardadosDialog> createState() => _ElegirGuardadosDialogState();
}

class _ElegirGuardadosDialogState extends State<_ElegirGuardadosDialog> {
  late final Set<String> _elegidas = {
    for (final c in widget.store.subcuentasGuardadasEn(widget.grupo.id)) c.id,
  };

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final tema = Theme.of(context);
    final principales = store.grupos
        .where((g) => g.id != widget.grupo.id && g.tipo != TipoCuenta.intereses)
        .toList();
    return DialogoFormulario(
      titulo: 'Ahorros guardados en ${widget.grupo.nombre}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          if (principales.every((g) => store.cuentasDe(g.id).isEmpty))
            const Text('Todavía no tenés subcuentas de ahorro.'),
          for (final g in principales)
            if (store.cuentasDe(g.id).isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(g.nombre, style: tema.textTheme.titleSmall)),
                    TextButton(
                      onPressed: () => setState(() {
                        final ids = store.cuentasDe(g.id).map((c) => c.id);
                        if (ids.every(_elegidas.contains)) {
                          _elegidas.removeAll(ids);
                        } else {
                          _elegidas.addAll(ids);
                        }
                      }),
                      child: const Text('Todas'),
                    ),
                  ],
                ),
              ),
              for (final c in store.cuentasDe(g.id))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _elegidas.contains(c.id),
                  onChanged: (v) =>
                      setState(() => v! ? _elegidas.add(c.id) : _elegidas.remove(c.id)),
                  title: Text(c.nombre),
                  secondary: Text(dinero(c.saldo)),
                ),
            ],
          BotonesFormulario(
            onGuardar: () async {
              await store.setGuardadasEn(widget.grupo.id, _elegidas);
              if (context.mounted) Navigator.pop(context);
            },
            onCancelar: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class _CuentaDialog extends StatefulWidget {
  const _CuentaDialog({required this.store, required this.grupo, this.existente});

  final FinanzasStore store;
  final GrupoAhorro grupo;
  final CuentaAhorro? existente;

  @override
  State<_CuentaDialog> createState() => _CuentaDialogState();
}

class _CuentaDialogState extends State<_CuentaDialog> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.existente?.nombre ?? '');
  late final _meta = TextEditingController(text: textoMonto(widget.existente?.meta));
  final _saldoInicial = TextEditingController();

  /// null = igual que el principal; '' = en ninguna; id = esa cuenta con intereses.
  late String? _guardadoEn = widget.existente?.guardadoEn;

  @override
  void dispose() {
    _nombre.dispose();
    _meta.dispose();
    _saldoInicial.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final e = widget.existente;
    final meta = leerMonto(_meta.text);
    final saldoInicial = leerMonto(_saldoInicial.text);
    await widget.store.guardarCuenta(
      CuentaAhorro(
        id: e?.id ?? nuevoId(),
        grupoId: widget.grupo.id,
        nombre: _nombre.text.trim(),
        meta: meta != null && meta > 0 ? meta : null,
        tasaAnual: e?.tasaAnual,
        guardadoEn: _guardadoEn,
        movimientos:
            e?.movimientos ??
            [
              if (saldoInicial != null && saldoInicial > 0)
                MovAhorro(
                  id: nuevoId(),
                  tipo: TipoMovAhorro.saldoInicial,
                  monto: saldoInicial,
                  fecha: hoySinHora(),
                ),
            ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final nueva = widget.existente == null;
    return DialogoFormulario(
      titulo: nueva ? 'Nueva subcuenta en ${widget.grupo.nombre}' : 'Editar subcuenta',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombre,
              autofocus: true,
              spellCheckConfiguration: ortografia(),
              textCapitalization: TextCapitalization.sentences,
              contextMenuBuilder: menuConCorrecciones,
              decoration: InputDecoration(
                labelText: 'Nombre',
                hintText: widget.grupo.tipo == TipoCuenta.ahorro
                    ? 'Ej: Motocicleta, Emergencia'
                    : 'Ej: Cuenta principal, Plazo a 6 meses',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
            ),
            const SizedBox(height: 16),
            CampoMonto(controller: _meta, etiqueta: 'Meta (opcional)', opcional: true),
            if (widget.grupo.tipo != TipoCuenta.intereses &&
                widget.store.cuentasConInteres.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _guardadoEn,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Guardado en'),
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(switch (widget.store.grupo(widget.grupo.grupoInteresId ?? '')) {
                      final g? => 'Igual que ${widget.grupo.nombre} (${g.nombre})',
                      null => 'Igual que ${widget.grupo.nombre} (ninguna)',
                    }),
                  ),
                  const DropdownMenuItem(value: '', child: Text('En ninguna cuenta con intereses')),
                  for (final g in widget.store.cuentasConInteres)
                    DropdownMenuItem(value: g.id, child: Text(g.nombre)),
                ],
                onChanged: (v) => setState(() => _guardadoEn = v),
              ),
            ],
            if (nueva) ...[
              const SizedBox(height: 16),
              CampoMonto(
                controller: _saldoInicial,
                etiqueta: 'Saldo inicial (opcional)',
                opcional: true,
              ),
            ],
            BotonesFormulario(onGuardar: _guardar, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}
