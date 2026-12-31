import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/nube.dart';
import '../main.dart' show nombreApp;
import '../util/tema.dart';

enum _Vista { entrar, registrar, olvide }

/// Pantalla de bloqueo igual a la de Finance: logo a la izquierda y, a la derecha, iniciar
/// sesión, crear cuenta o restablecer la contraseña (la misma cuenta que Finance).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.nube});

  final Nube nube;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  _Vista _vista = _Vista.entrar;

  void _ir(_Vista v) => setState(() {
    widget.nube.error = null;
    _vista = v;
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, c) {
          final ancho = c.maxWidth >= 768;
          final formulario = Padding(
            padding: EdgeInsets.all(ancho ? 56 : 32),
            child: switch (_vista) {
              _Vista.entrar => _Entrar(
                nube: widget.nube,
                alOlvidar: () => _ir(_Vista.olvide),
                alRegistrar: () => _ir(_Vista.registrar),
              ),
              _Vista.registrar => _Registrar(nube: widget.nube, alVolver: () => _ir(_Vista.entrar)),
              _Vista.olvide => _Olvide(nube: widget.nube, alVolver: () => _ir(_Vista.entrar)),
            },
          );
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1024),
                child: Material(
                  color: cs.surface,
                  elevation: 12,
                  shadowColor: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(28),
                  clipBehavior: Clip.antiAlias,
                  child: ancho
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(48),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Image.asset(Paleta.tema.rutaIcono, width: 224, height: 224),
                                      const SizedBox(height: 8),
                                      Text(
                                        nombreApp,
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: cs.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              VerticalDivider(width: 1, color: cs.outlineVariant),
                              Expanded(child: formulario),
                            ],
                          ),
                        )
                      : formulario,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Piezas comunes ─────────────────────────────

/// Etiqueta arriba del campo, como en Finance.
class _Campo extends StatelessWidget {
  const _Campo({required this.etiqueta, required this.child, this.accion});

  final String etiqueta;
  final Widget child;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  for (final (i, parte) in etiqueta.split('|').indexed)
                    TextSpan(
                      text: parte,
                      style: i == 0 ? null : TextStyle(color: tema.colorScheme.outline),
                    ),
                ],
              ),
              style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
            ?accion,
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

InputDecoration _decoracion(BuildContext context, String hint, {IconData? icono, Widget? sufijo}) {
  final cs = Theme.of(context).colorScheme;
  return InputDecoration(
    hintText: hint,
    prefixIcon: icono == null ? null : Icon(icono, size: 18, color: cs.outline),
    suffixIcon: sufijo,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  );
}

Widget _botonPrincipal(BuildContext context, String texto, VoidCallback? onPressed) => FilledButton(
  onPressed: onPressed,
  style: FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(52),
    shape: const StadiumBorder(),
    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
  ),
  child: Text(texto),
);

Widget _volver(BuildContext context, VoidCallback alVolver) {
  final cs = Theme.of(context).colorScheme;
  return Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: cs.onSurfaceVariant, padding: EdgeInsets.zero),
      onPressed: alVolver,
      icon: const Icon(Icons.arrow_back, size: 16),
      label: const Text('Volver'),
    ),
  );
}

Widget _error(BuildContext context, String? error) => error == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );

// ───────────────────────────── Iniciar sesión ─────────────────────────────

class _Entrar extends StatefulWidget {
  const _Entrar({required this.nube, required this.alOlvidar, required this.alRegistrar});

  final Nube nube;
  final VoidCallback alOlvidar;
  final VoidCallback alRegistrar;

  @override
  State<_Entrar> createState() => _EntrarState();
}

class _EntrarState extends State<_Entrar> {
  final _form = GlobalKey<FormState>();
  late final _correo = TextEditingController(text: widget.nube.correoRecordado ?? '');
  late final _clave = TextEditingController(text: widget.nube.claveRecordada ?? '');
  bool _ver = false;
  bool _recordar = true;

  @override
  void dispose() {
    _correo.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    final ok = await widget.nube.iniciarSesion(_correo.text, _clave.text, recordar: _recordar);
    // El iPhone ofrece guardar el correo y la contraseña en el llavero.
    if (ok) TextInput.finishAutofillContext();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final ocupado = widget.nube.estado == EstadoNube.abriendo;
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Bienvenido',
              textAlign: TextAlign.center,
              style: tema.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 32),
            if (kIsWeb && widget.nube.conFaceId) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
                // Directo desde el toque: Safari solo pide Face ID como respuesta a un toque.
                onPressed: ocupado ? null : widget.nube.entrarConFaceId,
                icon: const Icon(Icons.face, size: 24),
                label: const Text('Entrar con Face ID'),
              ),
              const SizedBox(height: 24),
            ],
            _Campo(
              etiqueta: 'Correo',
              child: TextFormField(
                controller: _correo,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                decoration: _decoracion(context, 'tucorreo@ejemplo.com', icono: Icons.mail_outline),
                validator: (v) => (v ?? '').trim().contains('@') ? null : 'Escribe tu correo',
              ),
            ),
            const SizedBox(height: 20),
            _Campo(
              etiqueta: 'Contraseña',
              accion: TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: widget.alOlvidar,
                child: const Text('¿Olvidaste tu contraseña?'),
              ),
              child: TextFormField(
                controller: _clave,
                obscureText: !_ver,
                autofillHints: const [AutofillHints.password],
                decoration: _decoracion(
                  context,
                  'Tu contraseña',
                  icono: Icons.lock_outline,
                  sufijo: IconButton(
                    tooltip: _ver ? 'Ocultar' : 'Mostrar',
                    onPressed: () => setState(() => _ver = !_ver),
                    icon: Icon(
                      _ver ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 18,
                      color: cs.outline,
                    ),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty ? 'Escribe tu contraseña' : null,
                onFieldSubmitted: (_) => _enviar(),
              ),
            ),
            const SizedBox(height: 16),
            _error(context, widget.nube.error),
            Row(
              children: [
                SizedBox.square(
                  dimension: 24,
                  child: Checkbox(
                    value: _recordar,
                    onChanged: (v) => setState(() => _recordar = v!),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() => _recordar = !_recordar),
                  child: Text(
                    'Recordar',
                    style: tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _botonPrincipal(
              context,
              ocupado ? 'Verificando…' : 'Iniciar sesión',
              ocupado ? null : _enviar,
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '¿No tienes una cuenta? ',
                  style: tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: widget.alRegistrar,
                  child: const Text('Regístrate'),
                ),
              ],
            ),
            // Siempre con cuenta. (Solo aparece al probar la versión web en localhost.)
            if (kIsWeb && Uri.base.host == 'localhost') ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: cs.outline),
                  onPressed: ocupado ? null : widget.nube.usarSinCuenta,
                  child: const Text('Usar sin cuenta (solo en esta computadora)'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Crear cuenta ─────────────────────────────

class _Registrar extends StatefulWidget {
  const _Registrar({required this.nube, required this.alVolver});

  final Nube nube;
  final VoidCallback alVolver;

  @override
  State<_Registrar> createState() => _RegistrarState();
}

class _RegistrarState extends State<_Registrar> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  final _confirmar = TextEditingController();
  bool _ver = false;
  String? _errorLocal;

  @override
  void dispose() {
    for (final c in [_nombre, _correo, _clave, _confirmar]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    if (_clave.text != _confirmar.text) {
      setState(() => _errorLocal = 'Las contraseñas no coinciden.');
      return;
    }
    setState(() => _errorLocal = null);
    await widget.nube.registrarse(_correo.text, _clave.text, nombre: _nombre.text);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final ocupado = widget.nube.estado == EstadoNube.abriendo;
    final ojo = IconButton(
      tooltip: _ver ? 'Ocultar' : 'Mostrar',
      onPressed: () => setState(() => _ver = !_ver),
      icon: Icon(
        _ver ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 18,
        color: cs.outline,
      ),
    );
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _volver(context, widget.alVolver),
            const SizedBox(height: 8),
            Text(
              'Crear cuenta',
              style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Tus datos quedan ligados a este correo, en cualquier computadora donde inicies '
              'sesión.',
              style: tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            _Campo(
              etiqueta: 'Nombre completo| (opcional)',
              child: TextFormField(
                controller: _nombre,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                decoration: _decoracion(context, 'Ej. Ana Pérez Mora'),
              ),
            ),
            const SizedBox(height: 16),
            _Campo(
              etiqueta: 'Correo',
              child: TextFormField(
                controller: _correo,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                decoration: _decoracion(context, 'tucorreo@ejemplo.com'),
                validator: (v) => (v ?? '').trim().contains('@') ? null : 'Escribe tu correo',
              ),
            ),
            const SizedBox(height: 16),
            _Campo(
              etiqueta: 'Contraseña',
              child: TextFormField(
                controller: _clave,
                obscureText: !_ver,
                autofillHints: const [AutofillHints.newPassword],
                decoration: _decoracion(
                  context,
                  'Al menos 6 caracteres',
                  icono: Icons.lock_outline,
                  sufijo: ojo,
                ),
                validator: (v) =>
                    (v ?? '').length < 6 ? 'La contraseña debe tener al menos 6 caracteres' : null,
              ),
            ),
            const SizedBox(height: 16),
            _Campo(
              etiqueta: 'Confirmar contraseña',
              child: TextFormField(
                controller: _confirmar,
                obscureText: !_ver,
                autofillHints: const [AutofillHints.newPassword],
                decoration: _decoracion(context, 'Repite la contraseña'),
                validator: (v) => (v ?? '').isEmpty ? 'Repite la contraseña' : null,
                onFieldSubmitted: (_) => _enviar(),
              ),
            ),
            const SizedBox(height: 16),
            _error(context, _errorLocal ?? widget.nube.error),
            _botonPrincipal(
              context,
              ocupado ? 'Creando…' : 'Crear cuenta',
              ocupado ? null : _enviar,
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Restablecer contraseña ─────────────────────────────

class _Olvide extends StatefulWidget {
  const _Olvide({required this.nube, required this.alVolver});

  final Nube nube;
  final VoidCallback alVolver;

  @override
  State<_Olvide> createState() => _OlvideState();
}

class _OlvideState extends State<_Olvide> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  bool _enviado = false;
  bool _enviando = false;
  String? _errorEnvio;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _errorEnvio = null;
    });
    final error = await widget.nube.recuperarClave(_correo.text.trim());
    if (!mounted) return;
    setState(() {
      _enviando = false;
      _errorEnvio = error;
      _enviado = error == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _volver(context, widget.alVolver),
          const SizedBox(height: 8),
          Text(
            'Restablecer contraseña',
            style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 24),
          if (_enviado)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Te mandamos un correo a '),
                    TextSpan(
                      text: _correo.text.trim(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(
                      text:
                          ' con un enlace para poner una contraseña nueva. Revísalo (y la carpeta '
                          'de spam) y luego vuelve aquí a iniciar sesión.',
                    ),
                  ],
                ),
                style: tema.textTheme.bodyMedium?.copyWith(color: const Color(0xFF059669)),
              ),
            )
          else ...[
            _Campo(
              etiqueta: 'Correo de tu cuenta',
              child: TextFormField(
                controller: _correo,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: _decoracion(context, 'tucorreo@ejemplo.com'),
                validator: (v) => (v ?? '').trim().contains('@') ? null : 'Escribe tu correo',
                onFieldSubmitted: (_) => _enviar(),
              ),
            ),
            const SizedBox(height: 16),
            _error(context, _errorEnvio),
            _botonPrincipal(
              context,
              _enviando ? 'Enviando…' : 'Enviar enlace para restablecer',
              _enviando ? null : _enviar,
            ),
          ],
        ],
      ),
    );
  }
}
