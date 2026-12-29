// ignore_for_file: deprecated_member_use

import 'dart:ui' as ui;

import 'package:digit_roll/digit_roll.dart';
import 'package:digit_roll/src/digit_roll.dart' show RenderDigits;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const style = TextStyle(fontSize: 20, height: 1.5, color: Color(0xFF000000));

Widget app(Widget child, {TextDirection direction = TextDirection.ltr}) => MediaQuery(
      data: const MediaQueryData(),
      child: Directionality(
        textDirection: direction,
        child: Center(child: RepaintBoundary(child: child)),
      ),
    );

Widget roll(String text, {TextStyle style = style, TextDirection direction = TextDirection.ltr}) => app(
      DigitRoll(text, style: style, duration: const Duration(seconds: 1), curve: Curves.linear),
      direction: direction,
    );

RenderDigits render(WidgetTester tester) => tester.allRenderObjects.whereType<RenderDigits>().single;

/// The digit in each place, counted from the end.
Map<int, double> digits(WidgetTester tester) => {
      for (final slot in render(tester).slots)
        if (slot.run == '0') slot.place: slot.value
    };

const half = Duration(milliseconds: 500);

void main() {
  Future<void> change(WidgetTester tester, String from, String to) async {
    await tester.pumpWidget(roll(from));
    await tester.pumpWidget(roll(to));
  }

  testWidgets('is still at first, and looks exactly like Text when it is', (tester) async {
    Future<Uint8List> picture(Widget child) async {
      await tester.pumpWidget(app(child));
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary));
      return (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return bytes!.buffer.asUint8List();
      }))!;
    }

    for (final text in ['₦ 1,234.50', '-12', 'none', '٣٫٥ د.إ']) {
      final expected = await picture(Text(text, style: style));
      await tester.pumpWidget(app(DigitRoll(text, style: style)));
      expect(tester.hasRunningAnimations, isFalse);
      expect(await picture(DigitRoll(text, style: style)), expected, reason: text);
      // Also after it rolled there.
      await tester.pumpWidget(app(const DigitRoll('7', style: style)));
      expect(await picture(DigitRoll(text, style: style)), expected, reason: text);
    }
  });

  testWidgets('rolls up when the number grows, past nine too', (tester) async {
    await change(tester, '19', '21');
    await tester.pump(half);
    expect(digits(tester), {1: 1.5, 0: 10});
    await tester.pumpAndSettle();
    expect(digits(tester), {1: 2, 0: 1});
  });

  testWidgets('rolls down when it shrinks, also below zero', (tester) async {
    await change(tester, '21', '19');
    await tester.pump(half);
    expect(digits(tester), {1: 1.5, 0: 0});
    await change(tester, '-1', '-3');
    await tester.pump(half);
    expect(digits(tester)[0], lessThan(1));
  });

  testWidgets('digits keep their place when the number gets longer or shorter', (tester) async {
    await change(tester, r'$999', r'$1,000');
    await tester.pump(half);
    expect(digits(tester), {3: 0.5, 2: 9.5, 1: 9.5, 0: 9.5});
    final slots = {for (final slot in render(tester).slots) (slot.run, slot.place): slot};
    expect(slots[(r'$', -1)]!.x, 0);
    expect(slots[(r'$', -1)]!.opacity, 1);
    expect(slots[(',', 3)]!.opacity, 0.5);
    // The box grows from four characters to six.
    expect(render(tester).size.width, 100);
    expect(slots[('0', 2)]!.x, 40);
    await tester.pumpAndSettle();
    await tester.pumpWidget(roll(r'$999'));
    await tester.pump(half);
    expect(render(tester).size.width, 100);
    await tester.pumpAndSettle();
    expect(digits(tester), {2: 9, 1: 9, 0: 9});
  });

  testWidgets('a change halfway carries on from where the digits are', (tester) async {
    await change(tester, '10', '14');
    await tester.pump(half);
    expect(digits(tester), {1: 1, 0: 2});
    await tester.pumpWidget(roll('25'));
    expect(digits(tester), {1: 1, 0: 2});
    await tester.pump(half);
    expect(digits(tester), {1: 1.5, 0: 3.5});
    // Back down, while the first digit stays on its way.
    await tester.pumpWidget(roll('21'));
    await tester.pump(half);
    expect(digits(tester), {1: 1.75, 0: 2.25});
    await tester.pumpAndSettle();
    expect(digits(tester), {1: 2, 0: 1});
  });

  testWidgets('works in other scripts and from right to left', (tester) async {
    await tester.pumpWidget(roll('٩٩ د.إ', direction: TextDirection.rtl));
    await tester.pumpWidget(roll('١٠٠ د.إ', direction: TextDirection.rtl));
    await tester.pump(half);
    final slots = render(tester).slots;
    expect([
      for (final slot in slots)
        if (slot.run == '٠') slot.value
    ], unorderedEquals([0.5, 9.5, 9.5]));
    // The currency stays whole, and on the left.
    expect(slots.singleWhere((slot) => slot.place == 0 && slot.run != '٠').run, ' د.إ');
    expect(slots.singleWhere((slot) => slot.run == ' د.إ').x, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('a new colour does not stop the roll, a new size does', (tester) async {
    await change(tester, '1', '5');
    await tester.pump(half);
    await tester.pumpWidget(roll('5', style: style.copyWith(color: const Color(0xFF00FF00))));
    expect(digits(tester), {0: 3});
    await tester.pumpWidget(roll('5', style: style.copyWith(fontSize: 40)));
    expect(digits(tester), {0: 5});
    expect(render(tester).size, const Size(40, 60));
    await tester.pumpAndSettle();
  });

  testWidgets('the same text does not roll', (tester) async {
    await change(tester, '12', '12');
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('shrinks to fit, and gives its baseline and sizes', (tester) async {
    await tester.pumpWidget(
      app(const SizedBox(width: 50, child: Center(child: DigitRoll('12345', style: style)))),
    );
    expect(render(tester).size, const Size(50, 15));
    await tester.pumpWidget(
      app(
        const Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('A', style: TextStyle(fontSize: 40)),
            IntrinsicWidth(child: IntrinsicHeight(child: DigitRoll('12', style: style))),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(render(tester).size, const Size(40, 30));
  });

  testWidgets('a screen reader hears the whole new number at once', (tester) async {
    final semantics = tester.ensureSemantics();
    await change(tester, '₦ 10', '₦ 25');
    await tester.pump(half);
    expect(find.bySemanticsLabel('₦ 25'), findsOneWidget);
    await tester.pumpWidget(app(const DigitRoll('₦ 25', semanticsLabel: '25 naira')));
    expect(find.bySemanticsLabel('25 naira'), findsOneWidget);
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  for (final features in const [
    FakeAccessibilityFeatures(disableAnimations: true),
    FakeAccessibilityFeatures(reduceMotion: true),
  ]) {
    testWidgets('does not roll with $features', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = features;
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      Widget at(String text) => MaterialApp(home: Center(child: DigitRoll(text)));
      await tester.pumpWidget(at('1'));
      await tester.pumpWidget(at('5'));
      expect(digits(tester), {0: 5});
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('takes the style, text size and bold setting around it', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2), boldText: true),
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: DefaultTextStyle(style: TextStyle(fontSize: 10), child: DigitRoll('12'))),
        ),
      ),
    );
    expect(render(tester).size, const Size(40, 20));
  });

  testWidgets('roll picks the direction', (tester) async {
    Widget one(String text, RollDirection roll) =>
        app(DigitRoll(text, style: style, duration: const Duration(seconds: 1), curve: Curves.linear, roll: roll));
    await tester.pumpWidget(one('3', RollDirection.up));
    await tester.pumpWidget(one('1', RollDirection.up));
    await tester.pump(half);
    expect(digits(tester), {0: 7});
    await tester.pumpAndSettle();
    await tester.pumpWidget(one('3', RollDirection.down));
    await tester.pump(half);
    expect(digits(tester), {0: -3});
  });

  testWidgets('stagger starts each digit after the one to its left, and onEnd comes last', (tester) async {
    var ends = 0;
    Widget late(String text) => app(
          DigitRoll(
            text,
            style: style,
            duration: const Duration(seconds: 1),
            curve: Curves.linear,
            stagger: half,
            onEnd: () => ends++,
          ),
        );
    await tester.pumpWidget(late('000'));
    await tester.pumpWidget(late('444'));
    await tester.pump(const Duration(seconds: 1));
    expect(digits(tester), {2: 4, 1: 2, 0: 0});
    // A change halfway carries on from there, and the first roll never ends.
    await tester.pumpWidget(late('555'));
    expect(digits(tester), {2: 4, 1: 2, 0: 0});
    await tester.pump(const Duration(milliseconds: 1900));
    expect(ends, 0);
    await tester.pumpAndSettle();
    expect(ends, 1);
    expect(digits(tester), {2: 5, 1: 5, 0: 5});
  });
}
