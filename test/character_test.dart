import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sync_music/brand/character.dart';

void main() {
  setUpAll(() async => Cast.read(await File('assets/characters.json').readAsString()));

  test('old emoji always get the same character', () {
    expect(Cast.faces, hasLength(16));
    expect(Cast.earned, hasLength(4));
    expect(Cast.nameFor('🐸'), 'Frog');
    expect(Cast.faceFor('🎸'), Cast.faceFor('🎸'));
    // The web site picks the same ones: see test/cast.test.js there.
    expect(
      [
        for (final e in ['🎸', '🎹', '🕶️', '👑', '👤']) Cast.nameFor(e),
      ],
      ['Disco', 'Boo', 'Boo', 'Cherry', 'Beat'],
    );
  });

  testWidgets('every character plays every mood and jumps', (tester) async {
    for (final name in [...Cast.faces.map(Cast.nameFor), 'Duo']) {
      for (final mood in name == 'Duo' ? Mood.values.where((m) => m != Mood.idle) : [Mood.idle, Mood.dancing, Mood.asleep]) {
        await tester.pumpWidget(
          Center(
            child: Character(name, width: 100, mood: mood, hype: mood.index),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull, reason: '$name $mood');
      }
    }
  });

  testWidgets('holds still when motion is reduced', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Center(child: Character('Frog', width: 100, mood: Mood.dancing)),
      ),
    );
    expect(await tester.pumpAndSettle(), 1);
  });
}
