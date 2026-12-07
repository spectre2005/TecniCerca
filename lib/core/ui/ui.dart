import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../format.dart';

export '../app_theme.dart' show AppThemeContext, AppColors, Motion, Radii;

/// Superficie táctil que se contrae ligeramente al pulsarla.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(Radii.card)),
    this.color,
    this.semanticLabel,
  });
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final Color? color;
  final String? semanticLabel;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return AnimatedScale(
      scale: _pressed && !context.reduceMotion ? .97 : 1,
      duration: Motion.press,
      curve: Motion.curve,
      child: Material(
        color: widget.color ?? Colors.transparent,
        borderRadius: widget.borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  widget.onTap!();
                }
              : null,
          onHighlightChanged: enabled
              ? (v) => setState(() => _pressed = v)
              : null,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Tarjeta base: superficie, borde fino y, en claro, sombra muy suave.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.radius = Radii.card,
    this.color,
    this.elevated = false,
    this.borderColor,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final bool elevated;
  final Color? borderColor;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final br = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: elevated ? c.shadow : null,
      ),
      child: Pressable(
        onTap: onTap,
        borderRadius: br,
        color: color ?? c.surface,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: br,
            border: Border.all(color: borderColor ?? c.line),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Encabezado de sección con acción opcional a la derecha.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.action,
    this.onAction,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final Widget? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: context.text.headlineSmall),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: context.text.bodySmall),
            ],
          ],
        ),
      ),
      ?action,
    ],
  );
}

/// Icono dentro de un cuadrado suave teñido con el color del servicio.
class IconSquircle extends StatelessWidget {
  const IconSquircle({
    super.key,
    required this.icon,
    this.color,
    this.size = 44,
    this.iconSize,
  });
  final IconData icon;
  final Color? color;
  final double size;
  final double? iconSize;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tono = color == null
        ? (fondo: c.accentSoft, trazo: c.accentInk)
        : c.tono(color!);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tono.fondo,
        borderRadius: BorderRadius.circular(size * .32),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: tono.trazo, size: iconSize ?? size * .54),
    );
  }
}

/// Apariencia de cada estado: color de fondo, de texto e icono.
({Color fondo, Color texto, IconData icono}) estiloEstado(
  BuildContext context,
  String estado,
) {
  final c = context.colors;
  return switch (estado) {
    'Pendiente' || 'En pausa' => (
      fondo: c.warningSoft,
      texto: c.warning,
      icono: estado == 'En pausa'
          ? Icons.pause_circle_outline_rounded
          : Icons.schedule_rounded,
    ),
    'Aceptada' => (
      fondo: c.accentSoft,
      texto: c.accentInk,
      icono: Icons.check_rounded,
    ),
    'Finalizada' || 'Completada' => (
      fondo: c.neutralSoft,
      texto: c.ink,
      icono: Icons.task_alt_rounded,
    ),
    _ => (fondo: c.dangerSoft, texto: c.danger, icono: Icons.close_rounded),
  };
}

/// Etiqueta de estado con icono y texto: nunca depende solo del color.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.estado, {super.key, this.compact = false});
  final String estado;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final e = estiloEstado(context, estado);
    return AnimatedContainer(
      duration: Motion.state,
      curve: Motion.curve,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: e.fondo,
        borderRadius: BorderRadius.circular(Radii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(e.icono, size: compact ? 13 : 15, color: e.texto),
          const SizedBox(width: 5),
          Text(
            estado,
            style: context.text.labelMedium!.copyWith(
              color: e.texto,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

const _pasos = ['Pendiente', 'Aceptada', 'Finalizada'];

int _indicePaso(String estado) => switch (estado) {
  'Pendiente' => 0,
  'Aceptada' => 1,
  'Finalizada' || 'Completada' => 2,
  _ => -1,
};

/// Progreso horizontal Pendiente → Aceptada → Finalizada.
class EstadoProgress extends StatelessWidget {
  const EstadoProgress({
    super.key,
    required this.estado,
    required this.activo,
    required this.inactivo,
    required this.texto,
    required this.textoTenue,
  });
  final String estado;
  final Color activo, inactivo, texto, textoTenue;
  @override
  Widget build(BuildContext context) {
    final actual = _indicePaso(estado);
    Widget punto(int i) {
      final hecho = i <= actual;
      final esActual = i == actual;
      return AnimatedContainer(
        duration: Motion.state,
        width: esActual ? 12 : 8,
        height: esActual ? 12 : 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hecho ? activo : Colors.transparent,
          border: hecho ? null : Border.all(color: inactivo, width: 2),
          boxShadow: esActual
              ? [
                  BoxShadow(
                    color: activo.withValues(alpha: .28),
                    spreadRadius: 4,
                  ),
                ]
              : null,
        ),
      );
    }

    Widget tramo(int i) => Expanded(
      child: AnimatedContainer(
        duration: Motion.state,
        height: 2,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: i < actual ? activo : inactivo,
      ),
    );

    return Semantics(
      label: 'Progreso: $estado',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 16,
            child: Row(
              children: [punto(0), tramo(0), punto(1), tramo(1), punto(2)],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < _pasos.length; i++)
                Text(
                  _pasos[i],
                  style: context.text.labelSmall!.copyWith(
                    color: i == actual ? texto : textoTenue,
                    fontWeight: i == actual ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// La ficha de servicio: una orden de trabajo con muescas laterales.
class ServiceTicket extends StatelessWidget {
  const ServiceTicket({
    super.key,
    required this.etiqueta,
    required this.titulo,
    required this.estado,
    this.detalle,
    this.onTap,
  });
  final String etiqueta, titulo, estado;
  final String? detalle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enCurso = _indicePaso(estado) >= 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.card),
        boxShadow: c.shadow,
      ),
      child: ClipPath(
        clipper: const _TicketClipper(),
        child: Pressable(
          onTap: onTap,
          color: c.ticket,
          borderRadius: BorderRadius.circular(Radii.card),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            etiqueta,
                            style: context.text.labelMedium!.copyWith(
                              color: c.ticketMuted,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            titulo,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleMedium!.copyWith(
                              color: c.ticketInk,
                            ),
                          ),
                          if (detalle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              detalle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall!.copyWith(
                                color: c.ticketMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: enCurso ? c.ticketAccent : c.ticketLine,
                        borderRadius: BorderRadius.circular(Radii.chip),
                      ),
                      child: Text(
                        estado,
                        style: context.text.labelMedium!.copyWith(
                          color: enCurso
                              ? const Color(0xFF0D1216)
                              : c.ticketInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (enCurso) ...[
                  const SizedBox(height: 16),
                  CustomPaint(
                    size: const Size(double.infinity, 1.5),
                    painter: _DashPainter(c.ticketLine),
                  ),
                  const SizedBox(height: 14),
                  EstadoProgress(
                    estado: estado,
                    activo: c.ticketAccent,
                    inactivo: c.ticketLine,
                    texto: c.ticketInk,
                    textoTenue: c.ticketMuted,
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

class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper();
  @override
  Path getClip(Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(Radii.card),
    );
    const r = 9.0;
    final y = size.height < 120 ? size.height / 2 : 62.0 + r;
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: r))
      ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: r));
    return Path.combine(
      PathOperation.difference,
      Path()..addRRect(rect),
      notches,
    );
  }

  @override
  bool shouldReclip(_TicketClipper oldClipper) => false;
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + 5, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Línea de tiempo vertical para el detalle de una solicitud.
class EstadoTimeline extends StatelessWidget {
  const EstadoTimeline({
    super.key,
    required this.estado,
    required this.creada,
    this.descripciones = const {},
  });
  final String estado;
  final DateTime creada;
  final Map<String, String> descripciones;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final actual = _indicePaso(estado);
    if (actual < 0) {
      final e = estiloEstado(context, estado);
      return Row(
        children: [
          Icon(e.icono, color: e.texto),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              estado == 'Rechazada'
                  ? 'El técnico no pudo atender esta solicitud.'
                  : 'Esta solicitud fue cancelada.',
              style: context.text.bodyMedium,
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < _pasos.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 22,
                  child: Column(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= actual ? c.accent : Colors.transparent,
                          border: i <= actual
                              ? null
                              : Border.all(color: c.line, width: 2),
                          boxShadow: i == actual
                              ? [
                                  BoxShadow(
                                    color: c.accentSoft,
                                    spreadRadius: 5,
                                  ),
                                ]
                              : null,
                        ),
                        child: i < actual
                            ? Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: c.onAccent,
                              )
                            : null,
                      ),
                      if (i < _pasos.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: i < actual ? c.accent : c.line,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < _pasos.length - 1 ? 18 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pasos[i],
                          style: context.text.titleSmall!.copyWith(
                            color: i <= actual ? c.ink : c.muted,
                            fontWeight: i <= actual
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        if (i == 0)
                          Text(
                            Formato.corta(creada),
                            style: context.text.bodySmall,
                          )
                        else if (descripciones[_pasos[i]] != null &&
                            i <= actual)
                          Text(
                            descripciones[_pasos[i]]!,
                            style: context.text.bodySmall,
                          ),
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

/// Estado vacío con icono, mensaje y una acción opcional.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(icon, size: 36, color: c.accentInk),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.headlineSmall,
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(color: c.muted),
            ),
          ),
          if (action != null) ...[const SizedBox(height: 22), action!],
        ],
      ),
    );
  }
}

/// Fila de información con icono tenue.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Icon(icon, size: 18, color: context.colors.muted),
      ),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: context.text.bodySmall)),
    ],
  );
}

/// Lista agrupada al estilo de Ajustes de iOS.
class GroupedSection extends StatelessWidget {
  const GroupedSection({super.key, required this.children, this.title});
  final String? title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              title!,
              style: context.text.labelMedium!.copyWith(color: c.muted),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(color: c.line),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.card),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: c.line),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class GroupedTile extends StatelessWidget {
  const GroupedTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.destructive = false,
    this.iconColor,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;
  final Color? iconColor;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = destructive ? c.danger : c.ink;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: destructive ? c.dangerSoft : c.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: destructive ? c.danger : (iconColor ?? c.accentInk),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.text.bodyLarge!.copyWith(
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall,
                      ),
                  ],
                ),
              ),
              trailing ??
                  (onTap == null || destructive
                      ? const SizedBox.shrink()
                      : Icon(Icons.chevron_right_rounded, color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Estrellas de valoración (solo lectura).
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.promedio,
    this.total,
    this.size = 15,
  });
  final double promedio;
  final int? total;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label:
          'Valoración ${promedio.toStringAsFixed(1)} de 5'
          '${total == null ? '' : ', $total opiniones'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: size + 2, color: c.brass),
          const SizedBox(width: 3),
          Text(
            promedio.toStringAsFixed(1).replaceAll('.', ','),
            style: context.text.labelMedium!.copyWith(
              color: c.brass,
              fontWeight: FontWeight.w600,
              fontSize: size - 1,
            ),
          ),
          if (total != null) ...[
            const SizedBox(width: 4),
            Text(
              '($total)',
              style: context.text.labelMedium!.copyWith(
                color: c.muted,
                fontSize: size - 2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Selector de 1 a 5 estrellas.
class RatingInput extends StatelessWidget {
  const RatingInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 36,
  });
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            key: ValueKey('rating-$i'),
            tooltip: '$i ${i == 1 ? 'estrella' : 'estrellas'}',
            isSelected: i <= value,
            onPressed: onChanged == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onChanged!(i);
                  },
            icon: AnimatedScale(
              scale: i <= value ? 1.08 : 1,
              duration: Motion.press,
              child: Icon(
                i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color: i <= value ? c.brass : c.muted,
              ),
            ),
          ),
      ],
    );
  }
}

/// Aparición suave (desplazamiento corto + opacidad) con retraso opcional.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 12,
  });
  final Widget child;
  final Duration delay;
  final double offset;
  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  // El retraso forma parte de la misma animación: no deja temporizadores.
  late final _c = AnimationController(
    vsync: this,
    duration: Motion.page + widget.delay,
  )..forward();
  late final _a = CurvedAnimation(
    parent: _c,
    curve: Interval(
      widget.delay.inMicroseconds / (Motion.page + widget.delay).inMicroseconds,
      1,
      curve: Motion.emphasized,
    ),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _a.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Muestra un mensaje breve con el estilo de la app.
void avisar(BuildContext context, String mensaje) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mensaje)));
}

/// Marco de la barra inferior: una línea fina superior, al estilo de iOS.
class BottomBarFrame extends StatelessWidget {
  const BottomBarFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.colors.line)),
    ),
    child: child,
  );
}
