import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servicios_tecnicos/features/learning/learning_page.dart';
import 'package:servicios_tecnicos/features/learning/service_video.dart';
import 'package:servicios_tecnicos/features/learning/service_guide.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in const [Size(360, 800), Size(800, 360)]) {
    testWidgets('Learning tabs work without native plugins at $size', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SafeArea(child: LearningPage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Una visita más sencilla'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Abrir video en mi equipo'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ServiceVideo),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Abrir video en mi equipo'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Guía web'));
      await tester.pumpAndSettle();
      expect(find.text('Guías de los fabricantes'), findsOneWidget);
      expect(find.byTooltip('Recargar guía'), findsNothing);
      expect(
        find.text('Ayuda para tu computadora con Windows'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Consejos'));
      await tester.pumpAndSettle();
      expect(find.text('Una visita más sencilla'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  test('Video incluido y guías externas HTTPS', () async {
    final data = await rootBundle.load(
      'assets/videos/mantenimiento_equipo.mp4',
    );
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    expect(bytes.length, greaterThan(1000));
    expect(ascii.decode(bytes.sublist(4, 8)), 'ftyp');

    expect(ServiceGuide.enlaces, hasLength(4));
    for (final enlace in ServiceGuide.enlaces) {
      expect(Uri.parse(enlace.$3).scheme, 'https');
    }
  });
}
