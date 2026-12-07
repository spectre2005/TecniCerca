import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/models/ficha_tecnico.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/features/favorites/favorites_page.dart';
import 'package:servicios_tecnicos/features/services/tecnico_detail_page.dart';

import 'support/tecnicos_fake.dart';

const _cliente = Usuario(
  id: 1,
  rol: Rol.cliente,
  nombre: 'Cliente',
  apellido: 'Prueba',
  correo: 'cliente@example.com',
  direccion: '',
  especialidades: [],
);

class _Repo extends TecnicosFake {
  _Repo(super.local);
  final List<ComentarioTecnico> _comments = [];
  @override
  Future<List<ComentarioTecnico>> comentarios(int id) async =>
      List.of(_comments);
  @override
  Future<void> comentar(Usuario cliente, int tecnico, String texto) async {
    _comments.removeWhere((c) => c.clienteId == cliente.id);
    _comments.add(
      ComentarioTecnico(
        clienteId: cliente.id,
        nombre: cliente.nombre,
        texto: texto,
        fecha: DateTime.now(),
      ),
    );
    notifyListeners();
  }
}

void main() {
  testWidgets('estrella guarda y panel permite quitar de favoritos', (
    tester,
  ) async {
    final repo = _Repo(LocalDatabase(factory: databaseFactoryFfi));
    final state = AppState(usuario: _cliente, tecnicos: repo);
    final ficha = await repo.ficha(2);
    await tester.pumpWidget(
      MaterialApp(
        home: TecnicoDetailPage(
          state: state,
          tecnico: ficha.tecnico,
          servicio: serviciosDisponibles.first,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Guardar en favoritos'));
    await tester.pumpAndSettle();
    expect(repo.guardados, {2});
    expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
    await tester.pumpWidget(MaterialApp(home: FavoritesPage(state: state)));
    await tester.pumpAndSettle();
    expect(find.text('Técnico Registrado'), findsOneWidget);
    await tester.tap(find.byTooltip('Quitar de favoritos'));
    await tester.pumpAndSettle();
    expect(repo.guardados, isEmpty);
    expect(find.textContaining('Aún no tienes favoritos'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
    repo.dispose();
  });
  testWidgets('cliente publica comentario desde la ficha sin trabajo previo', (
    tester,
  ) async {
    final repo = _Repo(LocalDatabase(factory: databaseFactoryFfi));
    final state = AppState(usuario: _cliente, tecnicos: repo);
    final ficha = await repo.ficha(2);
    await tester.pumpWidget(
      MaterialApp(
        home: TecnicoDetailPage(
          state: state,
          tecnico: ficha.tecnico,
          servicio: serviciosDisponibles.first,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(TextField),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Muy buena comunicación');
    await tester.scrollUntilVisible(
      find.text('Publicar comentario'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Publicar comentario'));
    await tester.pumpAndSettle();
    expect((await repo.comentarios(2)).single.texto, 'Muy buena comunicación');
    await tester.scrollUntilVisible(
      find.text('Muy buena comunicación'),
      -150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Muy buena comunicación'), findsOneWidget);
    expect(find.text('Editar mi comentario'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
    repo.dispose();
  });
}
