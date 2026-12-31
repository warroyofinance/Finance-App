import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import 'package:flutter/services.dart';

import '../cashew/ventanas.dart';
import '../data/finanzas_store.dart';
import '../data/nube.dart';
import '../main.dart' show nombreApp, urlCodigo, versionApp;
import '../models/cuenta.dart';
import '../models/movimiento.dart';
import '../util/colores.dart';
import '../util/formato.dart';
import '../util/imagenes.dart';
import '../util/ortografia.dart';
import '../widgets/avatar_perfil.dart';
import '../widgets/cuentas.dart';
import '../widgets/retenido.dart' show MenuEditarEliminar;
import '../util/tipo_cambio.dart';
import '../widgets/campos.dart';
import '../util/firebase_rest.dart' show reglasWallet;
import '../widgets/encabezado_pagina.dart';
import 'panel_screen.dart' show iconoEstadoNube;
import 'cuenta_detalle_page.dart';
import 'carga_datos_page.dart' show CampoClaveGemini, dialogoFuente, iconoFuente;
import '../util/texto.dart';
import '../util/tema.dart';
import '../widgets/tarjeta.dart';

const _tipoJson = XTypeGroup(label: 'Respaldo de Finance', extensions: ['json']);

class ConfiguracionPage extends StatelessWidget {
  const ConfiguracionPage({super.key, required this.store, this.nube});

  final FinanzasStore store;
  final Nube? nube;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        EncabezadoPagina(
          titulo: 'Configuración',
          subtitulo: 'Apariencia, moneda, ortografía, categorías y tus datos',
          store: store,
          conMes: false,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Seccion(
                        titulo: 'Perfil',
                        icono: Icons.person_outline,
                        child: _Perfil(store: store),
                      ),
                      _Seccion(
                        titulo: 'Tema de la App',
                        icono: Icons.palette_outlined,
                        child: _Temas(store: store),
                      ),
                      if (nube != null)
                        _Seccion(
                          titulo: 'Cuenta en la Nube',
                          icono: Icons.cloud_outlined,
                          abierta: nube!.sinReglas,
                          child: _CuentaNube(nube: nube!),
                        ),
                      _Seccion(
                        titulo: 'Cuentas',
                        icono: Icons.account_balance_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Cuentas(store: store),
                            const Divider(height: 32),
                            _MetodosPago(store: store),
                          ],
                        ),
                      ),
                      _Seccion(
                        titulo: 'Moneda',
                        icono: Icons.payments_outlined,
                        child: _Moneda(store: store),
                      ),
                      _Seccion(
                        titulo: 'Tipo de Cambio',
                        icono: Icons.currency_exchange,
                        child: _TipoCambio(store: store),
                      ),
                      _Seccion(
                        titulo: 'Bancos y Aplicaciones',
                        icono: Icons.upload_file_outlined,
                        child: _Fuentes(store: store),
                      ),
                      _Seccion(
                        titulo: 'Asistente con IA',
                        icono: Icons.auto_awesome_outlined,
                        child: CampoClaveGemini(store: store),
                      ),
                      // Usa los diccionarios de Windows: no está en la versión web.
                      if (!kIsWeb)
                        _Seccion(
                          titulo: 'Corrector Ortográfico',
                          icono: Icons.spellcheck,
                          child: _Ortografia(store: store),
                        ),
                      _Seccion(
                        titulo: 'Categorías',
                        icono: Icons.label_outline,
                        child: _Categorias(store: store),
                      ),
                      _Seccion(
                        titulo: 'Datos y Respaldo',
                        icono: Icons.backup_outlined,
                        child: _Datos(store: store),
                      ),
                      _Seccion(
                        titulo: 'Acerca de',
                        icono: Icons.info_outline,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Image.asset(Paleta.tema.rutaIcono, width: 48, height: 48),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    '$nombreApp · versión $versionApp · hecha con Flutter',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // Crédito y código fuente que pide la licencia de Cashew (GPL-3.0).
                            const Text('Usa código de Cashew, de James Kokoska · GPL-3.0'),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                OutlinedButton(
                                  onPressed: () => launchUrl(
                                    Uri.parse(urlCodigo),
                                    mode: LaunchMode.externalApplication,
                                  ),
                                  child: const Text('Código Fuente'),
                                ),
                                OutlinedButton(
                                  onPressed: () => showLicensePage(
                                    context: context,
                                    applicationName: nombreApp,
                                    applicationVersion: versionApp,
                                  ),
                                  child: const Text('Licencias'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (nube != null && nube!.conCuenta) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Paleta.aviso,
                              backgroundColor: Paleta.tarjeta,
                              minimumSize: const Size(0, 46),
                            ),
                            onPressed: () => _cerrarSesion(context, nube!),
                            icon: const Icon(Icons.logout, size: 18),
                            label: const Text('Cerrar Sesión'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tarjeta desplegable: aparece cerrada y se abre al hacer clic en el título.
class _Seccion extends StatefulWidget {
  const _Seccion({
    required this.titulo,
    required this.icono,
    required this.child,
    this.abierta = false,
  });

  final String titulo;
  final IconData icono;
  final Widget child;

  /// Empieza abierta (ej. cuando necesita atención).
  final bool abierta;

  @override
  State<_Seccion> createState() => _SeccionState();
}

class _SeccionState extends State<_Seccion> {
  late bool _abierta = widget.abierta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Tarjeta(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _abierta = !_abierta),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(widget.icono, size: 20, color: cs.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          enTitulo(widget.titulo),
                          style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _abierta ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(Icons.expand_more, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _abierta
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(height: 1),
                        const SizedBox(height: 16),
                        widget.child,
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _Cuentas extends StatelessWidget {
  const _Cuentas({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final activas = store.cuentasActivas;
    final archivadas = store.cuentasDinero.where((c) => c.archivada).toList();

    Widget fila(CuentaDinero c) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        // Ver el historial de movimientos y el saldo con el tiempo.
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CuentaDetallePage(store: store, cuentaId: c.id),
          ),
        ),
        leading: CircleAvatar(
          backgroundColor: tema.colorScheme.primary.withValues(alpha: 0.1),
          child: Icon(iconoCuentaDinero(c.tipo), color: tema.colorScheme.primary, size: 20),
        ),
        title: Text(c.archivada ? '${nombreCuentaDinero(c)} · Archivada' : nombreCuentaDinero(c)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              dinero(store.saldoCuenta(c.id)),
              style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (c.archivada)
              TextButton(
                onPressed: () => store.guardarCuentaDinero(c.copiar(archivada: false)),
                child: const Text('Restaurar'),
              )
            else
              MenuEditarEliminar(
                onEditar: () => dialogoCuentaDinero(context, store, existente: c),
                onEliminar: () async {
                  if (await confirmar(
                    context,
                    titulo: 'Eliminar ${c.nombre}',
                    mensaje:
                        'Si la cuenta ya tiene movimientos, traspasos o sobres se archiva '
                        '(conserva su historial y deja de aparecer para elegir).',
                  )) {
                    final archivada = await store.eliminarCuentaDinero(c.id);
                    if (archivada && context.mounted) avisar(context, 'Cuenta archivada');
                  }
                },
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activas.isEmpty)
          Text(
            'Todavía no agregaste cuentas. Empezá con tu banco principal y tu efectivo; '
            'poné como saldo inicial lo que tienen hoy.',
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          )
        else
          for (final c in activas) fila(c),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => dialogoCuentaDinero(context, store),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nueva cuenta'),
            ),
            OutlinedButton.icon(
              onPressed: () => dialogoTraspaso(context, store),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Traspaso entre cuentas'),
            ),
          ],
        ),
        if (archivadas.isNotEmpty)
          Theme(
            data: tema.copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Archivadas (${archivadas.length})', style: tema.textTheme.bodyMedium),
              children: [for (final c in archivadas) fila(c)],
            ),
          ),
      ],
    );
  }
}

/// Bancos y aplicaciones de donde se cargan archivos.
class _Fuentes extends StatelessWidget {
  const _Fuentes({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final fuentes = store.fuentesImportacion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fuentes.isEmpty)
          Text(
            'Todavía no agregaste ninguno.',
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        for (final f in fuentes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: tema.colorScheme.primary.withValues(alpha: 0.1),
              child: Icon(iconoFuente(f.tipo), color: tema.colorScheme.primary, size: 20),
            ),
            title: Text(f.nombre),
            trailing: MenuEditarEliminar(
              onEditar: () => dialogoFuente(context, store, existente: f),
              onEliminar: () async {
                if (await confirmar(
                  context,
                  titulo: 'Eliminar ${f.nombre}',
                  mensaje: 'Lo que ya cargaste desde ${f.nombre} se queda en Movimientos.',
                )) {
                  await store.eliminarFuente(f.id);
                }
              },
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => dialogoFuente(context, store),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Agregar banco o aplicación'),
          ),
        ),
      ],
    );
  }
}

/// Lista editable de métodos de pago: agregar, renombrar, ordenar y quitar.
class _MetodosPago extends StatelessWidget {
  const _MetodosPago({required this.store});

  final FinanzasStore store;

  Future<void> _editar(BuildContext context, [MetodoPago? anterior]) async {
    final nombre = await abrirFormulario<String>(
      context: context,
      builder: (_) => _NombreDialog(
        titulo: anterior == null ? 'Nuevo método de pago' : 'Renombrar método',
        inicial: anterior ?? '',
        ejemplo: 'Ej: Tarjeta BAC, PayPal, Cheque',
      ),
    );
    if (nombre == null) return;
    final ok = await store.guardarMetodoPago(nombre, anterior: anterior);
    if (!ok && context.mounted) avisar(context, 'Ya existe un método "$nombre"');
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final metodos = store.metodosPago;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Métodos de pago', style: tema.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(
          'Los que aparecen al registrar. Arrastrá para ordenarlos. Si renombrás uno, '
          'se actualiza en tus movimientos; si lo quitás, los movimientos lo conservan.',
          style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: store.moverMetodoPago,
          children: [
            for (final (i, m) in metodos.indexed)
              ListTile(
                key: ValueKey(m),
                contentPadding: EdgeInsets.zero,
                leading: ReorderableDragStartListener(
                  index: i,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.drag_indicator, color: tema.colorScheme.outline),
                      const SizedBox(width: 8),
                      Icon(iconoMetodo(m), color: tema.colorScheme.primary, size: 20),
                    ],
                  ),
                ),
                title: Text(m),
                trailing: MenuEditarEliminar(
                  onEditar: () => _editar(context, m),
                  onEliminar: () async {
                    if (await confirmar(
                      context,
                      titulo: 'Quitar "$m"',
                      accion: 'Quitar',
                      mensaje:
                          'Deja de aparecer al registrar. '
                          'Los movimientos que ya lo usan lo conservan.',
                    )) {
                      await store.eliminarMetodoPago(m);
                    }
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _editar(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nuevo método de pago'),
          ),
        ),
      ],
    );
  }
}

/// Pide un nombre (con corrector) y lo devuelve al cerrar.
class _NombreDialog extends StatefulWidget {
  const _NombreDialog({required this.titulo, required this.inicial, this.ejemplo});

  final String titulo;
  final String inicial;
  final String? ejemplo;

  @override
  State<_NombreDialog> createState() => _NombreDialogState();
}

class _NombreDialogState extends State<_NombreDialog> {
  late final _nombre = TextEditingController(text: widget.inicial);
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _listo() {
    if (_form.currentState!.validate()) Navigator.pop(context, _nombre.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: widget.titulo,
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
              decoration: InputDecoration(labelText: 'Nombre', hintText: widget.ejemplo),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
              onFieldSubmitted: (_) => _listo(),
            ),
            BotonesFormulario(onGuardar: _listo, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

/// Tipo de cambio del dólar: el del BCCR (se actualiza solo) o uno escrito a mano.
class _TipoCambio extends StatelessWidget {
  const _TipoCambio({required this.store});

  final FinanzasStore store;

  Future<void> _manual(BuildContext context) async {
    final valor = await abrirFormulario<(double, double?)>(
      context: context,
      builder: (_) => _TipoCambioDialog(actual: store.tipoCambio),
    );
    if (valor != null) await store.setTipoCambioManual(valor.$1, compra: valor.$2);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tc = store.tipoCambio;
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    Widget dato(String titulo, String valor) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: gris),
        const SizedBox(height: 2),
        Text(valor, style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tc == null)
          Text(
            'Todavía no hay tipo de cambio. Actualizalo desde el BCCR (necesita internet) '
            'o escribilo a mano.',
            style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          )
        else ...[
          Wrap(
            spacing: 32,
            runSpacing: 12,
            children: [
              dato('Venta (se usa para convertir)', '₡${montoEditable(tc.venta)}'),
              dato('Compra', '₡${montoEditable(tc.compra)}'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${tc.manual ? 'Escrito a mano' : 'Banco Central de Costa Rica'} · '
            '${fechaLarga(tc.fecha)}',
            style: gris,
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: store.actualizandoTipoCambio
                  ? null
                  : () async {
                      final ok = await store.actualizarTipoCambio();
                      if (context.mounted) {
                        avisar(
                          context,
                          ok
                              ? 'Tipo de cambio actualizado'
                              : 'No se pudo consultar el BCCR. Revisá tu conexión.',
                        );
                      }
                    },
              icon: store.actualizandoTipoCambio
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh, size: 18),
              label: const Text('Actualizar desde el BCCR'),
            ),
            OutlinedButton.icon(
              onPressed: () => _manual(context),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Escribir a mano'),
            ),
          ],
        ),
      ],
    );
  }
}

class _TipoCambioDialog extends StatefulWidget {
  const _TipoCambioDialog({this.actual});

  final TipoCambio? actual;

  @override
  State<_TipoCambioDialog> createState() => _TipoCambioDialogState();
}

class _TipoCambioDialogState extends State<_TipoCambioDialog> {
  final _form = GlobalKey<FormState>();
  late final _venta = TextEditingController(text: textoMonto(widget.actual?.venta));
  late final _compra = TextEditingController(text: textoMonto(widget.actual?.compra));

  @override
  void dispose() {
    _venta.dispose();
    _compra.dispose();
    super.dispose();
  }

  void _listo() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (leerMonto(_venta.text)!, leerMonto(_compra.text)));
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: 'Tipo de Cambio a Mano',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoMonto(
              controller: _venta,
              etiqueta: 'Venta (₡ por \$)',
              autofocus: true,
              onSubmitted: _listo,
            ),
            const SizedBox(height: 16),
            CampoMonto(controller: _compra, etiqueta: 'Compra (opcional)', opcional: true),
            const SizedBox(height: 8),
            Text(
              'Queda fijo hasta que lo actualices desde el BCCR.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            BotonesFormulario(onGuardar: _listo, onCancelar: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

class _Moneda extends StatelessWidget {
  const _Moneda({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in Moneda.values)
              ChoiceChip(
                label: Text(m.nombre),
                selected: store.moneda == m,
                onSelected: (_) => store.setMoneda(m),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Así se ven los montos: ${dinero(1234567.5)}',
          style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Ortografia extends StatelessWidget {
  const _Ortografia({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final corrector = CorrectorOrtografico.instancia;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Revisar la ortografía mientras escribo'),
          value: store.ortografia,
          onChanged: store.setOrtografia,
        ),
        const SizedBox(height: 4),
        Text('Diccionarios', style: tema.textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in Diccionario.values)
              FilterChip(
                label: Text(
                  corrector.instalado(d) ? d.nombre : '${d.nombre} (no instalado en Windows)',
                ),
                selected: store.diccionarios.contains(d),
                onSelected: store.ortografia && corrector.instalado(d)
                    ? (v) => store.setDiccionario(d, v)
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 16),
        // Campo para probar: la clave cambia con los ajustes para que se vuelva a revisar.
        TextField(
          key: ValueKey((store.ortografia, store.diccionarios.length)),
          spellCheckConfiguration: ortografia(),
          textCapitalization: TextCapitalization.sentences,
          contextMenuBuilder: menuConCorrecciones,
          decoration: const InputDecoration(
            labelText: 'Probalo acá',
            hintText: 'Ej: Pague el recivo de la luz',
          ),
        ),
      ],
    );
  }
}

class _Perfil extends StatefulWidget {
  const _Perfil({required this.store});

  final FinanzasStore store;

  @override
  State<_Perfil> createState() => _PerfilState();
}

class _PerfilState extends State<_Perfil> {
  late final TextEditingController _nombre = TextEditingController(
    text: widget.store.nombreUsuario,
  );

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    await widget.store.setNombreUsuario(_nombre.text);
    if (mounted) avisar(context, 'Nombre guardado');
  }

  Future<void> _cambiarFoto() async {
    try {
      final foto = await elegirFotoPerfil();
      if (foto != null) await widget.store.setFotoPerfil(foto);
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo abrir esa imagen');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AvatarPerfil(
              nombre: store.nombreUsuario.isEmpty ? 'Mi perfil' : store.nombreUsuario,
              fotoBase64: store.fotoPerfil,
              radio: 36,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _cambiarFoto,
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: Text(store.fotoPerfil == null ? 'Agregar foto' : 'Cambiar foto'),
                  ),
                  if (store.fotoPerfil != null)
                    TextButton(
                      onPressed: () => store.setFotoPerfil(null),
                      child: const Text('Quitar foto'),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nombre,
                spellCheckConfiguration: ortografia(),
                textCapitalization: TextCapitalization.sentences,
                contextMenuBuilder: menuConCorrecciones,
                decoration: const InputDecoration(labelText: 'Tu Nombre'),
                onSubmitted: (_) => _guardar(),
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: FilledButton(onPressed: _guardar, child: const Text('Guardar')),
            ),
          ],
        ),
      ],
    );
  }
}

/// Categorías de cada página. "Añadir categoría" pide el nombre y para qué página es.
class _Categorias extends StatelessWidget {
  const _Categorias({required this.store});

  final FinanzasStore store;

  Future<void> _anadir(BuildContext context) async {
    final resultado = await abrirFormulario<(TipoCategoria, String)>(
      context: context,
      builder: (_) => const _NuevaCategoriaDialog(),
    );
    if (resultado == null) return;
    final (tipo, nombre) = resultado;
    final ok = await store.agregarCategoriaEn(tipo, nombre);
    if (!context.mounted) return;
    avisar(
      context,
      ok ? '"$nombre" agregada en ${tipo.nombre}' : 'Ya existe "$nombre" en ${tipo.nombre}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.icon(
          onPressed: () => _anadir(context),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Añadir categoría'),
        ),
        for (final t in TipoCategoria.values) ...[
          const SizedBox(height: 20),
          Text(
            t.nombre,
            style: tema.textTheme.titleSmall?.copyWith(
              color: switch (t) {
                TipoCategoria.gasto => colorEgreso,
                TipoCategoria.ingreso => colorIngreso,
                _ => tema.colorScheme.primary,
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in store.categoriasDe(t))
                InputChip(
                  label: Text(c),
                  onDeleted:
                      (t == TipoCategoria.gasto || t == TipoCategoria.ingreso) &&
                          store.categoriasDe(t).length <= 1
                      ? null
                      : () => store.eliminarCategoriaEn(t, c),
                  deleteButtonTooltipMessage: 'Quitar',
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _NuevaCategoriaDialog extends StatefulWidget {
  const _NuevaCategoriaDialog();

  @override
  State<_NuevaCategoriaDialog> createState() => _NuevaCategoriaDialogState();
}

class _NuevaCategoriaDialogState extends State<_NuevaCategoriaDialog> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  TipoCategoria _tipo = TipoCategoria.gasto;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _listo() {
    if (_form.currentState!.validate()) Navigator.pop(context, (_tipo, _nombre.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: 'Nueva Categoría',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('¿Para qué página es?', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in TipoCategoria.values)
                  ChoiceChip(
                    label: Text(t.nombre),
                    selected: _tipo == t,
                    onSelected: (_) => setState(() => _tipo = t),
                  ),
              ],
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
                  TipoCategoria.gasto => 'Ej: Mascotas, Gimnasio',
                  TipoCategoria.ingreso => 'Ej: Ventas, Freelance',
                  TipoCategoria.compra => 'Ej: Electrodomésticos',
                  TipoCategoria.inventario => 'Ej: Cocina, Juegos',
                },
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Poné un nombre' : null,
              onFieldSubmitted: (_) => _listo(),
            ),
            BotonesFormulario(
              textoGuardar: 'Añadir',
              onGuardar: _listo,
              onCancelar: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cuenta en la nube: estado de la sincronización, sincronizar, contraseña y cerrar sesión.
class _CuentaNube extends StatelessWidget {
  const _CuentaNube({required this.nube});

  final Nube nube;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gris = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return ListenableBuilder(
      listenable: nube,
      builder: (context, _) {
        if (!nube.conCuenta) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estás usando Finance sin cuenta: tus datos quedan solo en esta computadora. '
                'Con una cuenta (la misma de Finance) se guardan en la nube y los ves en '
                'tus otras computadoras.',
                style: gris,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: nube.cerrarSesion,
                icon: const Icon(Icons.login, size: 18),
                label: const Text('Iniciar sesión o crear cuenta'),
              ),
            ],
          );
        }
        final ultima = nube.ultimaSincronizacion;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(iconoEstadoNube(nube), color: tema.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nube.correo ?? '', style: tema.textTheme.titleSmall),
                      Text(
                        nube.sincronizando
                            ? 'Sincronizando...'
                            : nube.aviso ??
                                  (ultima == null
                                      ? 'Sincronizado'
                                      : 'Sincronizado · ${fechaLarga(ultima)} '
                                            '${DateFormat('HH:mm').format(ultima)}'),
                        style: gris,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: nube.sincronizando ? null : nube.sincronizarAhora,
                  icon: const Icon(Icons.sync, size: 18),
                  label: const Text('Sincronizar ahora'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final error = await nube.recuperarClave(nube.correo!);
                    if (context.mounted) {
                      avisar(
                        context,
                        error ??
                            'Te enviamos un correo a ${nube.correo} para cambiar la contraseña',
                      );
                    }
                  },
                  icon: const Icon(Icons.password, size: 18),
                  label: const Text('Cambiar contraseña'),
                ),
                // Teléfono (web): entrar con Face ID sin escribir la contraseña. Se llama directo
                // desde el toque porque Safari solo pide Face ID como respuesta a un toque.
                if (kIsWeb && nube.faceIdDisponible)
                  if (nube.faceIdPorConfirmar)
                    FilledButton.tonalIcon(
                      onPressed: () {
                        final pedido = nube.confirmarFaceId();
                        pedido.then((e) {
                          if (context.mounted) avisar(context, e ?? 'Face ID activado');
                        });
                      },
                      icon: const Icon(Icons.face, size: 18),
                      label: const Text('Confirmar Face ID'),
                    )
                  else if (nube.conFaceId)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await nube.desactivarFaceId();
                        if (context.mounted) avisar(context, 'Face ID desactivado');
                      },
                      icon: const Icon(Icons.face_retouching_off, size: 18),
                      label: const Text('Quitar Face ID'),
                    )
                  else
                    FilledButton.tonalIcon(
                      onPressed: () {
                        final pedido = nube.activarFaceId();
                        pedido.then((e) {
                          if (!context.mounted) return;
                          avisar(
                            context,
                            e ??
                                (nube.faceIdPorConfirmar
                                    ? 'Tocá "Confirmar Face ID" para terminar'
                                    : 'Face ID activado'),
                          );
                        });
                      },
                      icon: const Icon(Icons.face, size: 18),
                      label: const Text('Activar Face ID'),
                    ),
                OutlinedButton.icon(
                  onPressed: nube.cerrarSesion,
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Cerrar sesión'),
                ),
              ],
            ),
            if (nube.sinReglas) ...[
              const SizedBox(height: 16),
              Text(
                'Falta un paso en Firebase',
                style: tema.textTheme.titleSmall?.copyWith(color: tema.colorScheme.error),
              ),
              const SizedBox(height: 4),
              Text(
                'Entrá a console.firebase.google.com → proyecto finance-app-f4d5a → Firestore → '
                'Reglas, y pegá esto dentro de "match /databases/{database}/documents { ... }". '
                'Después tocá Publicar y "Sincronizar ahora".',
                style: gris,
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SelectableText(
                  reglasWallet,
                  style: const TextStyle(fontFamily: 'Consolas', fontSize: 12),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(const ClipboardData(text: reglasWallet));
                    if (context.mounted) avisar(context, 'Reglas copiadas');
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copiar'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Datos extends StatelessWidget {
  const _Datos({required this.store});

  final FinanzasStore store;

  Future<void> _exportar(BuildContext context) async {
    final nombre = 'finanzas-respaldo-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.json';
    final destino = await getSaveLocation(
      suggestedName: nombre,
      acceptedTypeGroups: const [_tipoJson],
    );
    if (destino == null) return;
    await File(destino.path).writeAsString(store.respaldoTexto);
    if (context.mounted) avisar(context, 'Respaldo guardado en ${destino.path}');
  }

  Future<void> _importar(BuildContext context) async {
    final archivo = await openFile(acceptedTypeGroups: const [_tipoJson]);
    if (archivo == null || !context.mounted) return;
    if (!await confirmar(
      context,
      titulo: 'Importar Respaldo',
      accion: 'Importar',
      mensaje:
          'Esto reemplaza TODOS tus datos actuales por los del respaldo. '
          'Si querés conservarlos, exportá un respaldo primero.',
    )) {
      return;
    }
    try {
      await store.importar(await archivo.readAsString());
      if (context.mounted) avisar(context, 'Respaldo importado');
    } catch (_) {
      if (context.mounted) {
        avisar(context, 'Ese archivo no es un respaldo válido. No se cambió nada.');
      }
    }
  }

  Future<void> _borrar(BuildContext context) async {
    if (!await confirmar(
      context,
      titulo: 'Borrar Todos los Datos',
      accion: 'Borrar todo',
      mensaje:
          'Se borran movimientos, presupuestos, ahorros, pagos, cobros, compras, '
          'salario y sobres. '
          'No se puede deshacer si no tenés un respaldo.',
    )) {
      return;
    }
    await store.borrarTodo();
    if (context.mounted) avisar(context, 'Datos borrados');
  }

  @override
  Widget build(BuildContext context) {
    final ruta = store.rutaDatos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            // En la web no se puede elegir dónde guardar (los datos ya están en la nube).
            if (!kIsWeb)
              FilledButton.tonalIcon(
                onPressed: () => _exportar(context),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Exportar respaldo'),
              ),
            OutlinedButton.icon(
              onPressed: () => _importar(context),
              icon: const Icon(Icons.upload_outlined, size: 18),
              label: const Text('Importar respaldo'),
            ),
            if (ruta != null && !kIsWeb && Platform.isWindows)
              OutlinedButton.icon(
                onPressed: () => Process.run('explorer', [ruta]),
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: const Text('Abrir carpeta de datos'),
              ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: colorEgreso),
              onPressed: () => _borrar(context),
              icon: const Icon(Icons.delete_forever_outlined, size: 18),
              label: const Text('Borrar todos los datos'),
            ),
          ],
        ),
        if (ruta != null) ...[
          const SizedBox(height: 12),
          SelectableText('Ubicación: $ruta', style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}

/// Confirma y cierra la sesión (se suben los últimos cambios antes).
Future<void> _cerrarSesion(BuildContext context, Nube nube) async {
  final ok = await confirmar(
    context,
    titulo: 'Cerrar sesión',
    accion: 'Cerrar sesión',
    mensaje:
        'Se suben tus últimos cambios y se cierra la sesión de ${nube.correo}. '
        'Tus datos quedan guardados en la nube.',
  );
  if (ok) await nube.cerrarSesion();
}

/// Elegir el tema (colores de toda la app e ícono).
class _Temas extends StatelessWidget {
  const _Temas({required this.store});

  final FinanzasStore store;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final t in TemaApp.values)
          SizedBox(
            width: 240,
            child: _OpcionTema(tema: t, elegido: store.tema == t, onTap: () => store.setTema(t)),
          ),
      ],
    );
  }
}

/// Vista previa en miniatura de un tema (menú, tarjeta del saldo y dos tarjetas).
class _OpcionTema extends StatelessWidget {
  const _OpcionTema({required this.tema, required this.elegido, required this.onTap});

  final TemaApp tema;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = coloresDe(tema);
    final borde = elegido ? Paleta.acento : Paleta.borde;
    Widget barra(double ancho, Color color, {double alto = 6}) => Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
    );
    final apagado = c.menuFondo.computeLuminance() < 0.2
        ? c.menuIcono.withValues(alpha: 0.6)
        : c.borde;
    return Semantics(
      selected: elegido,
      button: true,
      label: tema.nombre,
      child: Material(
        color: Paleta.tarjeta,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: borde, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 110,
                    decoration: BoxDecoration(
                      color: c.fondo,
                      border: Border.all(color: c.borde),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 58,
                          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                          decoration: BoxDecoration(
                            color: c.menuFondo,
                            border: Border(right: BorderSide(color: c.borde)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              barra(30, c.acento, alto: 10),
                              const SizedBox(height: 6),
                              barra(42, apagado),
                              const SizedBox(height: 6),
                              barra(42, apagado),
                              const SizedBox(height: 6),
                              barra(32, apagado),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: c.heroe,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      for (var i = 0; i < 2; i++) ...[
                                        if (i > 0) const SizedBox(width: 6),
                                        Expanded(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: c.tarjeta,
                                              border: Border.all(color: c.borde),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Image.asset(tema.rutaIcono, width: 40, height: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tema.nombre,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: borde, width: 2),
                      ),
                      child: elegido
                          ? Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Paleta.acento,
                                shape: BoxShape.circle,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
