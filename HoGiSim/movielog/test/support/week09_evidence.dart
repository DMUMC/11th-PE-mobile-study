import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const captureWeek09 = bool.fromEnvironment('WEEK09_CAPTURE');

Future<void> prepareWeek09Evidence() async {
  if (!captureWeek09 || !Platform.isWindows) return;
  final iconFont = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await iconFont.load();
  final koreanFont = File(r'C:\Windows\Fonts\malgun.ttf');
  if (await koreanFont.exists()) {
    final fontData = await koreanFont.readAsBytes();
    for (final family in ['Manrope', 'Roboto']) {
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(fontData)))).load();
    }
  }
}

Future<void> captureWeek09Frame(WidgetTester tester, String name) async {
  if (!captureWeek09) return;
  await tester.runAsync(() async {
    final view = tester.binding.renderViews.single;
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & view.size);
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final directory = Directory('docs/evidence/week09');
      await directory.create(recursive: true);
      await File('${directory.path}/$name.png').writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  });
}
