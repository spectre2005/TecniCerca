import 'package:flutter/material.dart';

import '../models/horario_atencion.dart';

class HorarioEditor extends StatelessWidget {
  const HorarioEditor({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });
  final HorarioAtencion value;
  final ValueChanged<HorarioAtencion> onChanged;
  final bool enabled;
  Future<void> _hora(BuildContext context, int index, bool inicio) async {
    final turno = value.turnos[index];
    final minutos = inicio ? turno.inicio : turno.fin;
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutos ~/ 60, minute: minutos % 60),
      initialEntryMode: TimePickerEntryMode.dialOnly,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (hora == null) return;
    final turnos = List<Turno>.of(value.turnos);
    final m = hora.hour * 60 + hora.minute;
    turnos[index] = inicio ? Turno(m, turno.fin) : Turno(turno.inicio, m);
    onChanged(HorarioAtencion(dias: value.dias, turnos: turnos));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Horario de atención',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      const Text(
        'Marca los días y añade turnos. El tiempo entre turnos queda libre para tus descansos.',
      ),
      Wrap(
        spacing: 6,
        children: [
          for (var i = 1; i <= 7; i++)
            FilterChip(
              label: Text(
                const ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'][i - 1],
              ),
              selected: value.dias.contains(i),
              onSelected: !enabled
                  ? null
                  : (selected) {
                      final dias = value.dias.toSet();
                      if (selected) {
                        dias.add(i);
                      } else {
                        dias.remove(i);
                      }
                      onChanged(
                        HorarioAtencion(
                          dias: dias.toList()..sort(),
                          turnos: value.turnos,
                        ),
                      );
                    },
            ),
        ],
      ),
      for (var i = 0; i < value.turnos.length; i++)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Turno ${i + 1}'),
                OutlinedButton(
                  onPressed: enabled ? () => _hora(context, i, true) : null,
                  child: Text(HorarioAtencion.hora(value.turnos[i].inicio)),
                ),
                const Text('a'),
                OutlinedButton(
                  onPressed: enabled ? () => _hora(context, i, false) : null,
                  child: Text(HorarioAtencion.hora(value.turnos[i].fin)),
                ),
                IconButton(
                  tooltip: 'Quitar turno',
                  onPressed: enabled
                      ? () {
                          final turnos = List<Turno>.of(value.turnos)
                            ..removeAt(i);
                          onChanged(
                            HorarioAtencion(dias: value.dias, turnos: turnos),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        ),
      TextButton.icon(
        onPressed: !enabled || value.turnos.length >= 4
            ? null
            : () => onChanged(
                HorarioAtencion(
                  dias: value.dias,
                  turnos: [
                    ...value.turnos,
                    value.turnos.isEmpty
                        ? const Turno(480, 720)
                        : const Turno(840, 1080),
                  ],
                ),
              ),
        icon: const Icon(Icons.add),
        label: const Text('Añadir turno'),
      ),
      if (value.error != null)
        Text(
          value.error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
