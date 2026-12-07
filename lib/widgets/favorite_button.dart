import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ui/ui.dart';
import '../data/tecnicos_repository.dart';
import '../state/app_state.dart';

class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    required this.state,
    required this.tecnicoId,
  });
  final AppState state;
  final String tecnicoId;
  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  bool _selected = false, _busy = false;
  @override
  void initState() {
    super.initState();
    widget.state.tecnicos?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.state.tecnicos?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final s = widget.state;
    if (s.usuario == null || s.tecnicos == null) return;
    try {
      final selected = await s.tecnicos!.esFavorito(
        s.usuario!,
        TecnicosRepository.idDe(widget.tecnicoId),
      );
      if (mounted) setState(() => _selected = selected);
    } catch (_) {
      /* Puede reintentarse pulsando la estrella. */
    }
  }

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final s = widget.state;
      if (s.esInvitado && await s.onLogin!() != true) return;
      if (!mounted || s.usuario == null || s.tecnicos == null) {
        return;
      }
      final id = TecnicosRepository.idDe(widget.tecnicoId);
      final selected = await s.tecnicos!.esFavorito(s.usuario!, id);
      await s.tecnicos!.favorito(s.usuario!, id, !selected);
      HapticFeedback.lightImpact();
      if (mounted) setState(() => _selected = !selected);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo actualizar tu favorito. Inténtalo nuevamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: ValueKey('favorite-${widget.tecnicoId}'),
    tooltip: _selected ? 'Quitar de favoritos' : 'Guardar en favoritos',
    onPressed:
        _busy ||
            widget.state.usuario?.id ==
                int.tryParse(widget.tecnicoId.replaceFirst('usuario-', ''))
        ? null
        : _toggle,
    icon: AnimatedSwitcher(
      duration: Motion.state,
      transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
      child: Icon(
        _selected ? Icons.star_rounded : Icons.star_border_rounded,
        key: ValueKey(_selected),
        color: _selected ? context.colors.brass : context.colors.muted,
      ),
    ),
  );
}
