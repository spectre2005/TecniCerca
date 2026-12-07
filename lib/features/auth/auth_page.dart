import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';
import '../../data/catalogo.dart';
import '../../data/usuarios_repository.dart';
import '../../models/usuario.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.repository, required this.onLogin});
  final UsuariosRepository repository;
  final Future<void> Function(Usuario) onLogin;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController(),
      _apellido = TextEditingController(),
      _correo = TextEditingController(),
      _password = TextEditingController(),
      _confirm = TextEditingController(),
      _profesion = TextEditingController();
  bool _registro = false, _busy = false;
  Rol _rol = Rol.cliente;
  final Set<String> _cats = {};
  String? _error;
  @override
  void dispose() {
    for (final c in [
      _nombre,
      _apellido,
      _correo,
      _password,
      _confirm,
      _profesion,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_registro &&
        _rol == Rol.tecnico &&
        _cats.isEmpty &&
        _profesion.text.trim().isEmpty) {
      setState(() => _error = 'Selecciona al menos una especialidad');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = _registro
          ? await widget.repository.registrar(
              nombre: _nombre.text,
              apellido: _apellido.text,
              correo: _correo.text,
              password: _password.text,
              rol: _rol,
              especialidades: _rol == Rol.tecnico ? _cats.toList() : [],
              profesion: _rol == Rol.tecnico ? _profesion.text.trim() : '',
            )
          : await widget.repository.login(_correo.text, _password.text);
      if (!mounted) return;
      await widget.onLogin(user);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is CuentaException
              ? e.mensaje
              : 'No se pudo acceder al almacenamiento. Inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  bool _verPassword = false;

  Widget _ojo() => IconButton(
    tooltip: _verPassword ? 'Ocultar contraseña' : 'Mostrar contraseña',
    onPressed: () => setState(() => _verPassword = !_verPassword),
    icon: Icon(
      _verPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Form(
            key: _form,
            child: AutofillGroup(
              // Formulario corto: se construye completo para que el
              // autocompletado y la validación vean todos los campos.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          Icons.handyman_rounded,
                          color: c.onAccent,
                          size: 30,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    AnimatedSwitcher(
                      duration: Motion.state,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: AlignmentDirectional.centerStart,
                        children: [...previous, ?current],
                      ),
                      child: Text(
                        _registro ? 'Crea tu cuenta' : 'Iniciar sesión',
                        key: ValueKey(_registro),
                        style: context.text.displaySmall,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _registro
                          ? 'Contrata especialistas o publica tus servicios.'
                          : 'Especialistas de confianza para tu hogar, cerca de ti.',
                      style: context.text.bodyLarge!.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 28),
                    if (_registro) ...[
                      for (final e in [
                        (_nombre, 'Nombre', AutofillHints.givenName),
                        (_apellido, 'Apellido', AutofillHints.familyName),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: TextFormField(
                            controller: e.$1,
                            enabled: !_busy,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: [e.$3],
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(labelText: e.$2),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Campo obligatorio'
                                : null,
                          ),
                        ),
                      DropdownButtonFormField<Rol>(
                        initialValue: _rol,
                        borderRadius: BorderRadius.circular(Radii.control),
                        decoration: const InputDecoration(
                          labelText: 'Tipo de cuenta',
                        ),
                        items: Rol.values
                            .map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text(
                                  r == Rol.cliente ? 'Cliente' : 'Técnico',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: _busy
                            ? null
                            : (r) => setState(() => _rol = r!),
                      ),
                      AnimatedSize(
                        duration: Motion.state,
                        curve: Motion.curve,
                        alignment: Alignment.topCenter,
                        child: _rol != Rol.tecnico
                            ? const SizedBox(width: double.infinity)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 20),
                                  Text(
                                    'Selecciona tus especialidades',
                                    style: context.text.titleSmall,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _profesion,
                                    enabled: !_busy,
                                    maxLength: 100,
                                    decoration: const InputDecoration(
                                      labelText: 'Profesión u oficio (si no encuentras tu categoría)',
                                    ),
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: serviciosDisponibles
                                        .map(
                                          (s) => FilterChip(
                                            label: Text(s.nombre),
                                            selected: _cats.contains(s.id),
                                            onSelected: _busy
                                                ? null
                                                : (v) => setState(() {
                                                    if (v) {
                                                      _cats.add(s.id);
                                                    } else {
                                                      _cats.remove(s.id);
                                                    }
                                                  }),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _correo,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Correo electrónico',
                      ),
                      validator: UsuariosRepository.validarCorreo,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: !_verPassword,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: [
                        _registro
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      textInputAction: _registro
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onFieldSubmitted: _registro || _busy
                          ? null
                          : (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        helperText: _registro ? 'Al menos 8 caracteres' : null,
                        suffixIcon: _ojo(),
                      ),
                      validator: (v) => v == null || v.isEmpty
                          ? 'Ingresa tu contraseña'
                          : _registro && v.length < 8
                          ? 'Usa al menos 8 caracteres'
                          : null,
                    ),
                    if (_registro) ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _confirm,
                        enabled: !_busy,
                        obscureText: !_verPassword,
                        decoration: const InputDecoration(
                          labelText: 'Confirmar contraseña',
                        ),
                        validator: (v) => v != _password.text
                            ? 'Las contraseñas no coinciden'
                            : null,
                      ),
                    ],
                    if (_error != null)
                      Container(
                        margin: const EdgeInsets.only(top: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.dangerSoft,
                          borderRadius: BorderRadius.circular(Radii.control),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: c.danger,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: context.text.bodySmall!.copyWith(
                                  color: c.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.muted,
                              ),
                            )
                          : Text(_registro ? 'Registrarme' : 'Entrar'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _registro = !_registro;
                              _error = null;
                              _password.clear();
                              _confirm.clear();
                              _form.currentState?.reset();
                            }),
                      child: Text(
                        _registro ? 'Ya tengo una cuenta' : 'Crear cuenta',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: c.muted,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Tu cuenta y tus solicitudes se guardan en este dispositivo.',
                            textAlign: TextAlign.center,
                            style: context.text.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
