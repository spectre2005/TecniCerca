import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';

import 'service_guide.dart';
import 'service_video.dart';

/// Las pestañas de clase aplicadas a consejos reales del servicio técnico.
class LearningPage extends StatefulWidget {
  const LearningPage({super.key});

  @override
  State<LearningPage> createState() => _LearningPageState();
}

class _LearningPageState extends State<LearningPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this)..addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 480;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!compact)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Un poco de ayuda antes de la visita',
                      style: context.text.headlineMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Consejos prácticos para cuidar tus equipos y preparar tu servicio.',
                      style: context.text.bodyMedium!.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: c.surfaceHigh,
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: TabBar(
                  controller: _tabs,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 5),
                  tabs: compact
                      ? const [
                          Tab(text: 'Consejos'),
                          Tab(text: 'Video'),
                          Tab(text: 'Guía web'),
                        ]
                      : const [
                          Tab(
                            height: 58,
                            text: 'Consejos',
                            icon: Icon(
                              Icons.lightbulb_outline_rounded,
                              size: 20,
                            ),
                          ),
                          Tab(
                            height: 58,
                            text: 'Video',
                            icon: Icon(
                              Icons.play_circle_outline_rounded,
                              size: 20,
                            ),
                          ),
                          Tab(
                            height: 58,
                            text: 'Guía web',
                            icon: Icon(Icons.language_rounded, size: 20),
                          ),
                        ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  const ServiceTips(),
                  ServiceVideo(active: _tabs.index == 1),
                  const ServiceGuide(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class ServiceTips extends StatelessWidget {
  const ServiceTips({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: context.colors.ticket,
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.handyman_outlined,
                color: context.colors.ticketAccent,
                size: 32,
              ),
              const SizedBox(height: 16),
              Text(
                'Una visita más sencilla',
                style: context.text.headlineSmall!.copyWith(
                  color: context.colors.ticketInk,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Cuéntanos qué ocurre. El especialista se encarga del diagnóstico.',
                style: context.text.bodyMedium!.copyWith(
                  color: context.colors.ticketMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // Los consejos siguen el orden real de preparación de una visita.
        const _TipCard(
          number: 1,
          icon: Icons.edit_note_rounded,
          title: 'Anota el problema',
          body: 'Indica desde cuándo ocurre, la marca del equipo y si aparece algún mensaje de error.',
        ),
        const _TipCard(
          number: 2,
          icon: Icons.add_location_alt_outlined,
          title: 'Confirma dónde te atendemos',
          body: 'Guarda tu dirección en el perfil. Podrás reutilizarla en tus próximas solicitudes.',
        ),
        const _TipCard(
          number: 3,
          icon: Icons.laptop_mac_rounded,
          title: 'Prepara tu computadora',
          body: 'Guarda tus archivos importantes y deja accesibles el equipo y su cargador para la revisión.',
        ),
        const _TipCard(
          number: 4,
          icon: Icons.verified_user_outlined,
          title: 'Revisa con tu especialista',
          body: 'Antes de iniciar, acuerden el trabajo y su costo. La limpieza interna y las reparaciones requieren una evaluación.',
        ),
      ],
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
  });
  final int number;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SurfaceCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconSquircle(icon: icon, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Paso $number',
                    style: context.text.labelSmall!.copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 2),
                  Text(title, style: context.text.titleSmall),
                  const SizedBox(height: 4),
                  Text(body, style: context.text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
