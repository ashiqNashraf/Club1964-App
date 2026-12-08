// Club 1964: the app's type is Lexend (lib/ui2/theme.dart `F`). Tests that
// measure text register it so layout is checked against the real glyph widths.
// Manrope stays registered by the callers as the fallback for scripts Lexend
// does not cover (Cyrillic, Devanagari, Thai, CJK).

import 'dart:io';

import 'package:flutter/services.dart';

bool _loaded = false;

Future<void> loadLexendForTest() async {
  if (_loaded) return;
  final files = Directory('assets/fonts/Lexend')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.ttf'));
  final loader = FontLoader('Lexend');
  for (final f in files) {
    loader.addFont(
        f.readAsBytes().then((b) => ByteData.sublistView(Uint8List.fromList(b))));
  }
  await loader.load();
  _loaded = true;
}
