import 'package:flutter/material.dart';

import '../../data/catalogo.dart';
import '../../state/app_state.dart';
import '../../widgets/service_category_card.dart';
import '../services/service_page.dart';

class ServiceCategoriesPage extends StatelessWidget {
  const ServiceCategoriesPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Todas las categorías')),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            itemCount: serviciosDisponibles.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: constraints.maxWidth >= 800
                  ? 6
                  : constraints.maxWidth >= 540
                  ? 4
                  : 3,
              mainAxisExtent:
                  126 + (MediaQuery.textScalerOf(context).scale(12) - 12) * 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 10,
            ),
            itemBuilder: (context, index) {
              final service = serviciosDisponibles[index];
              return ServiceCategoryCard(
                service: service,
                onTap: () async {
                  final created = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ServicePage(state: state, servicio: service),
                    ),
                  );
                  if (created == true && context.mounted) {
                    Navigator.of(context).pop(true);
                  }
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}
