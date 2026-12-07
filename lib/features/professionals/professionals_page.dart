import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';

import '../../models/ficha_tecnico.dart';
import '../../state/app_state.dart';
import '../../widgets/tecnico_row.dart';
import '../services/tecnico_detail_page.dart';

class ProfessionalsPage extends StatefulWidget {
  const ProfessionalsPage({super.key, required this.state});
  final AppState state;
  @override
  State<ProfessionalsPage> createState() => _ProfessionalsPageState();
}

class _ProfessionalsPageState extends State<ProfessionalsPage> {
  late Future<List<FichaTecnico>> _future = _buscar('');
  Future<List<FichaTecnico>> _buscar(String q) async =>
      await widget.state.tecnicos?.buscar(q) ?? [];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Explorar perfiles')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: TextField(
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              labelText: 'Buscar por nombre, profesión o categoría',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (q) => setState(() {
              _future = _buscar(q);
            }),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<FichaTecnico>>(
            future: _future,
            builder: (context, s) {
              if (!s.hasData) {
                return s.hasError
                    ? const EmptyState(
                        icon: Icons.cloud_off_outlined,
                        title: 'No se pudieron cargar los perfiles',
                        message:
                            'Vuelve a escribir tu búsqueda para reintentar.',
                      )
                    : const Center(child: CircularProgressIndicator());
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  if (s.data!.isEmpty)
                    const EmptyState(
                      icon: Icons.person_search_outlined,
                      title: 'Sin resultados',
                      message: 'No hay perfiles que coincidan con tu búsqueda.',
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        '${s.data!.length} ${s.data!.length == 1 ? 'especialista' : 'especialistas'}',
                        style: context.text.labelMedium!.copyWith(
                          color: context.colors.muted,
                        ),
                      ),
                    ),
                  for (final f in s.data!)
                    TecnicoRow(
                      ficha: f,
                      state: widget.state,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => TecnicoDetailPage(
                            state: widget.state,
                            tecnico: f.tecnico,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
