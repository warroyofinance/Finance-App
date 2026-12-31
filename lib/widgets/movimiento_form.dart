import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cashew/selector_categoria.dart';
import '../data/finanzas_store.dart';
import '../models/cuenta.dart';
import '../models/movimiento.dart';
import '../util/formato.dart';
import '../util/ortografia.dart';
import 'campos.dart';
import 'cuentas.dart';
import 'diferencial.dart';
import 'monto_moneda.dart';
import '../util/registro_rapido.dart';
import '../util/tema.dart';

enum _Modo { gasto, ingreso, traspaso, transferencia, diferencial }

/// Formulario de ingreso/gasto/transferencia (SINPE Móvil o bancaria) y traspaso entre cuentas
/// al registrar desde el botón +.
class MovimientoForm extends StatefulWidget {
  const MovimientoForm({
    super.key,
    required this.store,
    this.existente,
    required this.onGuardar,
    this.onCancelar,
    this.onTraspasoListo,
    this.onDiferencialListo,
    this.onGuardarConSobre,
    this.textoGuardar = 'Guardar',
    this.borrador,
  });

  /// Datos para empezar lleno (atajo del iPhone / Apple Pay): monto, comercio y tarjeta.
  final RegistroRapido? borrador;

  final FinanzasStore store;
  final Movimiento? existente;
  final Future<void> Function(Movimiento) onGuardar;

  /// Si se indica, un gasto nuevo puede pagarse con el dinero de un sobre (sale del sobre y
  /// de su cuenta, sin volver a restarse del disponible).
  final Future<void> Function(Movimiento, String sobreId)? onGuardarConSobre;
  final VoidCallback? onCancelar;

  /// Si se indica, aparece la opción "Traspaso" (se llama al registrarlo).
  final VoidCallback? onTraspasoListo;

  /// Si se indica, aparece la opción "Diferencial" (cambiario).
  final VoidCallback? onDiferencialListo;
  final String textoGuardar;

  @override
  State<MovimientoForm> createState() => _MovimientoFormState();
}

class _MovimientoFormState extends State<MovimientoForm> {
  final _form = GlobalKey<FormState>();
  final _focoMonto = FocusNode();
  late _Modo _modo;
  late String _categoria;
  late DateTime _fecha;
  late final TextEditingController _monto;
  late final TextEditingController _descripcion;
  String? _cuentaId;
  MetodoPago? _metodo;
  bool _guardando = false;

  /// Sobre del que sale el gasto (null = del disponible).
  String? _sobreId;

  /// Moneda en que se escribe el monto (si no es la principal, se convierte).
  late Moneda _moneda;
  late final TextEditingController _tipoCambio;

  /// Transferencia: por dónde, si se recibió (si no, se envió) y a quién.
  MedioTransferencia _medio = MedioTransferencia.sinpe;
  bool _recibida = false;
  late final TextEditingController _nombre;
  late final TextEditingController _telefono;
  late final TextEditingController _iban;

  TipoMovimiento get _tipo => _modo == _Modo.ingreso || (_modo == _Modo.transferencia && _recibida)
      ? TipoMovimiento.ingreso
      : TipoMovimiento.egreso;

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    _modo = e == null || e.tipo == TipoMovimiento.egreso ? _Modo.gasto : _Modo.ingreso;
    _categoria = e?.categoria ?? widget.store.categorias(_tipo).first;
    _fecha = e?.fecha ?? hoySinHora();
    // Si se registró en otra moneda, se edita en esa moneda con su tipo de cambio.
    final otra = e != null && e.enOtraMoneda ? Moneda.desdeCodigo(e.monedaOriginal) : null;
    _moneda = otra ?? monedaActual;
    _monto = TextEditingController(text: textoMonto(otra != null ? e!.montoOriginal : e?.monto));
    _tipoCambio = TextEditingController(
      text: textoMonto(otra != null ? e!.tipoCambio : widget.store.colonesPorDolar),
    );
    _descripcion = TextEditingController(text: e?.descripcion ?? '');
    final t = e?.transferencia;
    if (t != null) {
      _modo = _Modo.transferencia;
      _medio = t.medio;
      _recibida = e!.esIngreso;
    }
    _nombre = TextEditingController(text: t?.nombre ?? '');
    _telefono = TextEditingController(text: t?.telefono ?? '');
    _iban = TextEditingController(text: t?.iban ?? '');
    if (e != null) {
      _cuentaId = e.cuentaId;
      _metodo = e.metodo;
    } else {
      // Lo más probable: la misma cuenta y método del último registro.
      final ultimo = widget.store.recientes(1).firstOrNull;
      final cuenta = widget.store.cuentaDinero(ultimo?.cuentaId);
      if (cuenta != null && !cuenta.archivada) _cuentaId = cuenta.id;
      _metodo = ultimo?.metodo;
    }
    final b = widget.borrador;
    if (e == null && b != null) _aplicarBorrador(b);
  }

  /// Lo que llegó del atajo: tipo, monto, moneda, comercio (como descripción), la tarjeta
  /// como método de pago si coincide con uno, y la categoría que se usó antes en ese comercio.
  void _aplicarBorrador(RegistroRapido b) {
    final store = widget.store;
    _modo = b.tipo == TipoMovimiento.ingreso ? _Modo.ingreso : _Modo.gasto;
    if (b.moneda != null) _moneda = b.moneda!;
    if (b.monto != null) _monto.text = textoMonto(b.monto);
    _descripcion.text = b.comercio;
    final tarjeta = b.tarjeta.toLowerCase();
    if (tarjeta.isNotEmpty) {
      _metodo =
          store.metodosPago.where((m) => m.toLowerCase() == tarjeta).firstOrNull ??
          store.metodosPago
              .where((m) => tarjeta.contains(m.toLowerCase()) || m.toLowerCase().contains(tarjeta))
              .firstOrNull ??
          _metodo;
    }
    final categorias = store.categorias(_tipo);
    final sugerida = b.comercio.isEmpty ? null : store.categoriaSugerida(b.comercio, _tipo);
    _categoria = sugerida != null && categorias.contains(sugerida)
        ? sugerida
        : (categorias.contains(_categoria) ? _categoria : categorias.first);
  }

  @override
  void dispose() {
    _focoMonto.dispose();
    _monto.dispose();
    _tipoCambio.dispose();
    _descripcion.dispose();
    _nombre.dispose();
    _telefono.dispose();
    _iban.dispose();
    super.dispose();
  }

  /// Categorías del tipo actual; incluye la del movimiento aunque ya se haya borrado.
  List<String> get _categorias {
    final lista = [...widget.store.categorias(_tipo)];
    if (!lista.contains(_categoria) && widget.existente?.categoria == _categoria) {
      lista.add(_categoria);
    }
    return lista;
  }

  Future<void> _guardar() async {
    if (_guardando || !_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final e = widget.existente;
    final enOtra = _moneda != monedaActual;
    final original = leerMonto(_monto.text)!;
    final sobreId = _modo == _Modo.gasto ? _sobreId : null;
    final transferencia = _modo == _Modo.transferencia
        ? Transferencia(
            medio: _medio,
            nombre: _nombre.text.trim(),
            telefono: _medio == MedioTransferencia.sinpe ? _telefono.text.trim() : '',
            iban: _medio == MedioTransferencia.bancaria ? _iban.text.trim().toUpperCase() : '',
          )
        : null;
    final guardar = sobreId != null && widget.onGuardarConSobre != null
        ? (Movimiento m) => widget.onGuardarConSobre!(m, sobreId)
        : widget.onGuardar;
    await guardar(
      Movimiento(
        id: e?.id ?? nuevoId(),
        tipo: _tipo,
        monto: CampoMontoMoneda.convertido(widget.store, _monto.text, _moneda, _tipoCambio.text)!,
        categoria: _categoria,
        fecha: _fecha,
        descripcion: _descripcion.text.trim(),
        cuentaId: _cuentaId,
        metodo: transferencia == null ? _metodo : _metodoDe(_medio),
        montoOriginal: enOtra ? original : null,
        monedaOriginal: enOtra ? _moneda.codigo : null,
        tipoCambio: enOtra ? leerMonto(_tipoCambio.text) : null,
        transferencia: transferencia,
        diferencialDe: e?.diferencialDe,
      ),
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    // Al registrar uno nuevo, dejar el formulario listo para el siguiente
    // (se mantienen tipo, categoría, fecha y cuenta).
    if (e == null) {
      _monto.clear();
      _descripcion.clear();
      _nombre.clear();
      _telefono.clear();
      _iban.clear();
      _focoMonto.requestFocus();
    }
  }

  bool get _conSobres =>
      widget.onGuardarConSobre != null &&
      widget.existente == null &&
      _modo == _Modo.gasto &&
      widget.store.cuentasConSobres.any((c) => widget.store.sobresDe(c.id).isNotEmpty);

  /// Computadora: textos cortos ("Cómo Pagas", "Cuenta", "Descripción").
  bool get _escritorio => MediaQuery.sizeOf(context).width >= 720;

  Widget _campoSobre() {
    final store = widget.store;
    final sobres = [for (final c in store.cuentasConSobres) ...store.sobresDe(c.id)];
    return DropdownButtonFormField<String?>(
      initialValue: _sobreId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: _escritorio ? 'Cómo Pagas' : '¿Lo Pagás con un Sobre?',
      ),
      items: [
        DropdownMenuItem(
          value: null,
          child: Text(
            _escritorio ? 'Disponible (${dinero(store.disponible)})' : 'No, del disponible',
          ),
        ),
        for (final s in sobres)
          DropdownMenuItem(
            value: s.id,
            child: Text('${s.emoji.isEmpty ? '' : '${s.emoji} '}${s.nombre} (${dinero(s.saldo)})'),
          ),
      ],
      validator: (v) {
        if (v == null) return null;
        final s = sobres.firstWhere((x) => x.id == v);
        final monto = CampoMontoMoneda.convertido(store, _monto.text, _moneda, _tipoCambio.text);
        if (monto != null && monto > s.saldo + 0.005) {
          return 'El sobre solo tiene ${dinero(s.saldo)}';
        }
        return null;
      },
      onChanged: (v) => setState(() {
        _sobreId = v;
        final s = sobres.where((x) => x.id == v).firstOrNull;
        if (s != null && store.cuentaDinero(s.bancoId) != null) _cuentaId = s.bancoId;
      }),
    );
  }

  /// El método de pago que corresponde (el de la lista si existe con ese nombre).
  MetodoPago _metodoDe(MedioTransferencia medio) {
    final buscado = medio == MedioTransferencia.sinpe ? 'sinpe' : 'transfer';
    return widget.store.metodosPago.where((m) => m.toLowerCase().contains(buscado)).firstOrNull ??
        (medio == MedioTransferencia.sinpe ? 'SINPE Móvil' : 'Transferencia');
  }

  /// Contactos de SINPE usados antes (el más reciente primero, sin repetir).
  List<Transferencia> get _contactos {
    final vistos = <String>{};
    final lista = <Transferencia>[];
    final movs = [...widget.store.todos]..sort((a, b) => b.fecha.compareTo(a.fecha));
    for (final m in movs) {
      final t = m.transferencia;
      if (t == null || t.medio != MedioTransferencia.sinpe || t.nombre.isEmpty) continue;
      if (vistos.add('${t.nombre.toLowerCase()}|${t.telefono}')) lista.add(t);
      if (lista.length == 6) break;
    }
    return lista;
  }

  /// SINPE Móvil o Transferencia Bancaria, y si se envió o se recibió.
  List<Widget> _camposTransferencia() {
    final c = Paleta.actual;
    Widget pastilla(MedioTransferencia m) {
      final activo = _medio == m;
      return Expanded(
        child: Material(
          color: activo ? c.acento : c.tarjeta,
          shape: StadiumBorder(side: BorderSide(color: activo ? c.acento : c.borde)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => setState(() => _medio = m),
            child: Container(
              constraints: const BoxConstraints(minHeight: 42),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                m.nombre,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: activo ? c.sobreAcento : c.texto,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return [
      Row(
        children: [
          pastilla(MedioTransferencia.sinpe),
          const SizedBox(width: 8),
          pastilla(MedioTransferencia.bancaria),
        ],
      ),
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('Enviado'), icon: Icon(Icons.north_east)),
          ButtonSegment(value: true, label: Text('Recibido'), icon: Icon(Icons.south_west)),
        ],
        selected: {_recibida},
        onSelectionChanged: (v) => setState(() {
          _recibida = v.first;
          if (!_categorias.contains(_categoria)) _categoria = _categorias.first;
        }),
      ),
    ];
  }

  /// Contacto (SINPE: nombre y teléfono, con los usados antes) o titular e IBAN (bancaria).
  List<Widget> _camposDestino() {
    final c = Paleta.actual;
    final sinpe = _medio == MedioTransferencia.sinpe;
    final nombre = TextFormField(
      key: ValueKey('nombre-$sinpe'),
      controller: _nombre,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: sinpe ? 'Nombre del Contacto' : 'Nombre del Titular'),
    );
    final segundo = sinpe
        ? TextFormField(
            controller: _telefono,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]'))],
            decoration: const InputDecoration(labelText: 'Teléfono'),
          )
        : TextFormField(
            controller: _iban,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Cuenta IBAN'),
          );
    final contactos = sinpe ? _contactos : const <Transferencia>[];
    return [
      if (contactos.isNotEmpty) ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in contactos)
              _ChipContacto(
                contacto: t,
                activo: _nombre.text == t.nombre && _telefono.text == t.telefono,
                colores: c,
                onTap: () => setState(() {
                  _nombre.text = t.nombre;
                  _telefono.text = t.telefono;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      LayoutBuilder(
        builder: (context, caja) => caja.maxWidth < 420
            ? Column(children: [nombre, const SizedBox(height: 16), segundo])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nombre),
                  const SizedBox(width: 12),
                  Expanded(child: segundo),
                ],
              ),
      ),
      const SizedBox(height: 16),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final conTraspaso = widget.onTraspasoListo != null && widget.existente == null;
    // En el teléfono: selector como el del diseño (fondo gris, la opción elegida en blanco),
    // con las palabras enteras.
    final angosto = MediaQuery.sizeOf(context).width < 500;
    final opciones = [
      (_Modo.gasto, 'Gasto', Icons.arrow_upward),
      (_Modo.ingreso, 'Ingreso', Icons.arrow_downward),
      if (conTraspaso) (_Modo.traspaso, 'Traspaso', Icons.swap_horiz),
      (_Modo.transferencia, 'Transferencia', Icons.send_outlined),
      if (widget.onDiferencialListo != null && widget.existente == null)
        (_Modo.diferencial, 'Diferencial', Icons.currency_exchange),
    ];
    void elegir(_Modo modo) => setState(() {
      _modo = modo;
      if (_modo != _Modo.traspaso &&
          _modo != _Modo.diferencial &&
          !_categorias.contains(_categoria)) {
        _categoria = _categorias.first;
      }
    });
    // Con cinco no caben en una fila: dos filas, también en la computadora.
    final Widget selector = angosto || opciones.length > 4
        ? _SelectorMovil(
            opciones: [for (final (modo, texto, _) in opciones) (modo, texto)],
            elegido: _modo,
            onElegir: elegir,
          )
        : SegmentedButton<_Modo>(
            // Con cuatro opciones, sin íconos para que "Transferencia" quepa entera.
            showSelectedIcon: opciones.length < 4,
            segments: [
              for (final (modo, texto, icono) in opciones)
                ButtonSegment(
                  value: modo,
                  label: Text(texto),
                  icon: opciones.length < 4 ? Icon(icono) : null,
                ),
            ],
            selected: {_modo},
            onSelectionChanged: (s) => elegir(s.first),
          );

    if (_modo == _Modo.traspaso) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          selector,
          const SizedBox(height: 16),
          FormTraspaso(
            store: widget.store,
            onListo: widget.onTraspasoListo!,
            onCancelar: widget.onCancelar,
          ),
        ],
      );
    }

    if (_modo == _Modo.diferencial) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          selector,
          const SizedBox(height: 16),
          FormDiferencial(
            store: widget.store,
            onListo: widget.onDiferencialListo!,
            onCancelar: widget.onCancelar,
          ),
        ],
      );
    }

    return Form(
      key: _form,
      // Para actualizar el "se registra como" mientras se escribe en otra moneda.
      onChanged: _moneda == monedaActual ? null : () => setState(() {}),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          selector,
          const SizedBox(height: 16),
          if (_modo == _Modo.transferencia) ...[
            ..._camposTransferencia(),
            const SizedBox(height: 16),
          ],
          CampoMontoMoneda(
            store: widget.store,
            monto: _monto,
            tipoCambio: _tipoCambio,
            moneda: _moneda,
            onMoneda: (m) => setState(() => _moneda = m),
            focusNode: _focoMonto,
            autofocus: true,
            onSubmitted: _guardar,
          ),
          const SizedBox(height: 16),
          if (_modo == _Modo.transferencia) ..._camposDestino(),
          SelectorCategoria(
            key: ValueKey(_tipo),
            store: widget.store,
            categorias: _categorias,
            elegida: _categoria,
            onElegir: (c) => setState(() => _categoria = c),
          ),
          const SizedBox(height: 16),
          if (_conSobres) ...[_campoSobre(), const SizedBox(height: 16)],
          CamposCuentaMetodo(
            store: widget.store,
            cuentaId: _cuentaId,
            metodo: _metodo,
            conMetodo: _modo != _Modo.transferencia,
            etiquetaCuenta: _escritorio
                ? 'Cuenta'
                : (_tipo == TipoMovimiento.ingreso ? 'Entró a' : 'Salió de'),
            onCuenta: (v) => setState(() => _cuentaId = v),
            onMetodo: (v) => setState(() => _metodo = v),
          ),
          const SizedBox(height: 16),
          CampoFecha(fecha: _fecha, onCambio: (f) => setState(() => _fecha = f)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _descripcion,
            spellCheckConfiguration: ortografia(),
            textCapitalization: TextCapitalization.sentences,
            contextMenuBuilder: menuConCorrecciones,
            // Sigue siendo opcional aunque en la computadora no lo diga.
            decoration: InputDecoration(
              labelText: _escritorio ? 'Descripción' : 'Descripción (Opcional)',
            ),
            onFieldSubmitted: (_) => _guardar(),
          ),
          BotonesFormulario(
            onGuardar: _guardando ? null : _guardar,
            onCancelar: widget.onCancelar,
            textoGuardar: widget.textoGuardar,
          ),
        ],
      ),
    );
  }
}

/// Contacto de SINPE usado antes: iniciales y nombre; al tocarlo llena nombre y teléfono.
class _ChipContacto extends StatelessWidget {
  const _ChipContacto({
    required this.contacto,
    required this.activo,
    required this.colores,
    required this.onTap,
  });

  final Transferencia contacto;
  final bool activo;
  final ColoresTema colores;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = colores;
    final iniciales = contacto.nombre
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return Material(
      color: activo ? c.acentoSuave : c.tarjeta,
      shape: StadiumBorder(side: BorderSide(color: activo ? c.acento : c.borde)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: activo ? c.acento : c.suave,
                child: Text(
                  iniciales,
                  style: estiloMonto(12, color: activo ? c.sobreAcento : c.texto),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                contacto.nombre,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selector de tipo para el teléfono: pista gris y la opción elegida en una pastilla blanca.
/// Con cuatro opciones van en dos filas, para que cada palabra se lea entera.
class _SelectorMovil extends StatelessWidget {
  const _SelectorMovil({required this.opciones, required this.elegido, required this.onElegir});

  final List<(_Modo, String)> opciones;
  final _Modo elegido;
  final ValueChanged<_Modo> onElegir;

  @override
  Widget build(BuildContext context) {
    final c = Paleta.actual;
    final porFila = opciones.length > 4 ? 3 : (opciones.length > 3 ? 2 : opciones.length);
    final filas = [
      for (var i = 0; i < opciones.length; i += porFila)
        opciones.sublist(i, (i + porFila).clamp(0, opciones.length)),
    ];
    Widget opcion(_Modo modo, String texto) {
      final activo = modo == elegido;
      return Expanded(
        child: Semantics(
          button: true,
          selected: activo,
          child: Container(
            decoration: BoxDecoration(
              color: activo ? c.tarjeta : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              boxShadow: activo
                  ? const [BoxShadow(color: Color(0x1F14211C), blurRadius: 2, offset: Offset(0, 1))]
                  : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => onElegir(modo),
                child: Container(
                  height: 38,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      texto,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: activo ? FontWeight.w600 : FontWeight.w500,
                        color: activo ? c.texto : c.textoSuave,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.suave, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          for (var f = 0; f < filas.length; f++) ...[
            if (f > 0) const SizedBox(height: 3),
            Row(
              children: [
                for (var i = 0; i < filas[f].length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  opcion(filas[f][i].$1, filas[f][i].$2),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
