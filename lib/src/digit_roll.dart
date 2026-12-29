import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Which way the digits of a [DigitRoll] go.
enum RollDirection {
  /// Up when the number grows, down when it shrinks.
  auto,

  /// Always up.
  up,

  /// Always down.
  down,
}

/// One line of text whose digits roll to their new value when [text] changes.
///
/// ```dart
/// DigitRoll(currency.format(balance), style: const TextStyle(fontSize: 32))
/// ```
///
/// Everything rolls up when the number grows and down when it shrinks, unless [roll] says otherwise. The first text shows at once. A change halfway
/// carries on from where the digits are.
///
/// It looks like [Text] when it is still, and is made smaller when there is no room for all of it, so an amount is never
/// cut off. When the person has asked for reduced motion, the new text just shows.
class DigitRoll extends StatefulWidget {
  /// Shows [text], and rolls to it from the text before.
  const DigitRoll(
    this.text, {
    super.key,
    this.style,
    this.duration = const Duration(milliseconds: 600),
    this.curve = Curves.easeOutCubic,
    this.stagger = Duration.zero,
    this.roll = RollDirection.auto,
    this.onEnd,
    this.semanticsLabel,
  });

  /// The number as it should read, with its currency, separators and sign.
  final String text;

  /// Merged with the [DefaultTextStyle], as for [Text].
  final TextStyle? style;

  /// How long each digit takes to roll.
  final Duration duration;

  /// How a roll speeds up and slows down.
  final Curve curve;

  /// How much later each digit starts than the one to its left, so they land one after another.
  final Duration stagger;

  /// Which way the digits go.
  final RollDirection roll;

  /// Called when the digits have rolled to the end. Not when another change came first, or when nothing rolled because
  /// of reduced motion.
  final VoidCallback? onEnd;

  /// What a screen reader says instead of [text].
  final String? semanticsLabel;

  @override
  State<DigitRoll> createState() => _DigitRollState();
}

class _DigitRollState extends State<DigitRoll> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, value: 1);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // As Text does it.
    var style = widget.style;
    if (style == null || style.inherit) style = DefaultTextStyle.of(context).style.merge(style);
    if (MediaQuery.boldTextOf(context)) style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    return Semantics(
      label: widget.semanticsLabel ?? widget.text,
      child: _Digits(
        text: widget.text,
        style: style,
        duration: widget.duration,
        curve: widget.curve,
        stagger: widget.stagger,
        roll: widget.roll,
        onEnd: widget.onEnd,
        controller: _controller,
        // Two settings: Android's, and the one iOS calls Reduce Motion.
        still: MediaQuery.disableAnimationsOf(context) ||
            View.of(context).platformDispatcher.accessibilityFeatures.reduceMotion,
        scaler: MediaQuery.textScalerOf(context),
        direction: Directionality.of(context),
        locale: Localizations.maybeLocaleOf(context),
      ),
    );
  }
}

class _Digits extends LeafRenderObjectWidget {
  const _Digits({
    required this.text,
    required this.style,
    required this.duration,
    required this.curve,
    required this.stagger,
    required this.roll,
    required this.onEnd,
    required this.controller,
    required this.still,
    required this.scaler,
    required this.direction,
    required this.locale,
  });

  final String text;
  final TextStyle style;
  final Duration duration;
  final Curve curve;
  final Duration stagger;
  final RollDirection roll;
  final VoidCallback? onEnd;
  final AnimationController controller;
  final bool still;
  final TextScaler scaler;
  final TextDirection direction;
  final Locale? locale;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderDigits(this);

  @override
  void updateRenderObject(BuildContext context, RenderDigits renderObject) => renderObject.update(this);
}

/// A digit, or a run of anything else. Runs stay whole, because letters of some scripts join up.
@immutable
class _Slot {
  const _Slot(this.key, {required this.x, required this.width, required this.value, this.opacity = 1});

  /// What makes it the same slot in another text. See [RenderDigits._slots].
  final (String run, int place) key;
  final double x;
  final double width;

  /// The digit, going on past 9 and below 0 as it rolls. Always 0 for a run.
  final double value;
  final double opacity;

  /// The digit turns by [turn], and everything else moves by [t].
  static _Slot lerp(_Slot a, _Slot b, double t, double turn) => _Slot(
        b.key,
        x: lerpDouble(a.x, b.x, t)!,
        width: lerpDouble(a.width, b.width, t)!,
        value: lerpDouble(a.value, b.value, turn)!,
        opacity: lerpDouble(a.opacity, b.opacity, t)!,
      );
}

/// Lays out and paints a [DigitRoll]. Public for the tests of this package only.
class RenderDigits extends RenderBox with RelayoutWhenSystemFontsChangeMixin {
  /// Shows the text of the widget without rolling to it.
  // ignore: library_private_types_in_public_api
  RenderDigits(this._config);

  /// The zero of every script that Dart's and Flutter's number formats use, and a few more.
  static const _zeros = [
    0x30, 0x660, 0x6F0, 0x7C0, 0x966, 0x9E6, 0xA66, 0xAE6, 0xB66, 0xBE6, 0xC66, 0xCE6, //
    0xD66, 0xE50, 0xED0, 0xF20, 0x1040, 0x17E0, 0x1810,
  ];

  _Digits _config;

  /// Where each slot rolls from and to. Empty when the text is still.
  var _moves = <(_Slot, _Slot)>[];
  double _oldWidth = 0;

  /// The place of the first digit that rolls. The others wait for it.
  int _first = 0;

  TextPainter? _whole;
  final _parts = <String, TextPainter>{};

  double get _t => _at(_first);

  /// How far the digit in [place] has rolled.
  double _at(int place) {
    final _Digits(:controller, :duration, :stagger, :curve) = _config;
    if (stagger == Duration.zero) return curve.transform(controller.value);
    final passed = controller.duration! * controller.value - stagger * (_first - place).clamp(0, _first);
    if (passed >= duration) return 1;
    return passed.isNegative ? 0 : curve.transform(passed.inMicroseconds / duration.inMicroseconds);
  }

  double get _width => _moves.isEmpty ? _text.width : lerpDouble(_oldWidth, _text.width, _t)!;

  TextPainter get _text => _whole ??= _paint(_config.text);

  TextPainter _paint(String text) => TextPainter(
        text: TextSpan(text: text, style: _config.style),
        textDirection: _config.direction,
        textScaler: _config.scaler,
        locale: _config.locale,
        maxLines: 1,
      )..layout();

  void _forget() {
    _whole?.dispose();
    _whole = null;
    for (final part in _parts.values) {
      part.dispose();
    }
    _parts.clear();
  }

  /// Rolls to the text of the next widget.
  // ignore: library_private_types_in_public_api
  void update(_Digits next) {
    final old = _config;
    final sameLayout = old.style.compareTo(next.style).index < RenderComparison.layout.index &&
        old.scaler == next.scaler &&
        old.direction == next.direction &&
        old.locale == next.locale;
    final changed = old.text != next.text;
    if (!sameLayout) {
      // The places are those of another size, so carry on from the end.
      _moves = [];
      _forget();
      _config = next._with(old.text);
    }
    final from = changed ? _now() : const <_Slot>[];
    final ends = {for (final (_, to) in _moves) to.key: to};
    final width = changed ? _width : 0.0;
    if (changed || old.style != next.style) _forget();
    _config = next;
    if (changed) {
      final up = switch (next.roll) {
        RollDirection.auto => _number(old.text) <= _number(next.text),
        RollDirection.up => true,
        RollDirection.down => false,
      };
      _moves = next.still ? [] : _roll(from, ends, width, up);
      _first = _moves.fold(0, (first, move) => math.max(first, move.$1.key.$2));
      final time = next.duration + next.stagger * _first;
      if (time == Duration.zero) _moves = [];
      _oldWidth = width;
      if (_moves.isEmpty) {
        next.controller.value = 1;
      } else {
        next.controller.duration = time;
        next.controller.forward(from: 0).then((_) => _config.onEnd?.call());
      }
    }
    if (changed || !sameLayout) {
      markNeedsLayout();
    } else {
      markNeedsPaint();
    }
  }

  List<(_Slot, _Slot)> _roll(List<_Slot> from, Map<Object, _Slot> ends, double oldWidth, bool up) {
    final before = {for (final slot in from) slot.key: slot};
    // Slots that come and go move along with the end of the text.
    final grown = _text.width - oldWidth;
    double end(_Slot slot, double digit) {
      // It is on its way there already.
      if (ends[slot.key] case final end? when (end.value - digit) % 10 == 0) return end.value;
      final steps = (up ? digit - slot.value : slot.value - digit) % 10;
      return steps > 10 - 1e-6 ? slot.value : slot.value + (up ? steps : -steps);
    }

    final slots = _slots();
    final stay = {for (final slot in slots) slot.key};
    return [
      for (final slot in from)
        if (!stay.contains(slot.key))
          (slot, _Slot(slot.key, x: slot.x + grown, width: slot.width, value: end(slot, 0), opacity: 0)),
      for (final slot in slots)
        if (before[slot.key] ?? _Slot(slot.key, x: slot.x - grown, width: slot.width, value: 0, opacity: 0)
            case final old)
          (old, _Slot(slot.key, x: slot.x, width: slot.width, value: end(old, slot.value))),
    ];
  }

  /// What is on the screen now.
  List<_Slot> _now() =>
      _moves.isEmpty ? _slots() : [for (final (from, to) in _moves) _Slot.lerp(from, to, _t, _at(from.key.$2))];

  /// Each digit and run on the screen, in no order.
  @visibleForTesting
  List<({String run, int place, double x, double value, double opacity})> get slots => [
        for (final _Slot(key: (run, place), :x, :value, :opacity) in _now())
          (run: run, place: place, x: x, value: value, opacity: opacity),
      ];

  static int? _zeroOf(int char) {
    for (final zero in _zeros) {
      if (char >= zero && char < zero + 10) return zero;
    }
    return null;
  }

  static BigInt _number(String text) {
    final digits = [
      for (final char in text.runes)
        if (_zeroOf(char) case final zero?) char - zero,
    ].join();
    final number = BigInt.tryParse(digits) ?? BigInt.zero;
    return text.contains(RegExp('[-\u2212]')) ? -number : number;
  }

  /// The slots of the text when it is still. A slot is known by how many digits come after it, so digits keep their
  /// place when the number gets longer. What comes before the first digit always has place -1.
  List<_Slot> _slots() {
    final text = _config.text;
    final zeros = [for (final char in text.codeUnits) _zeroOf(char)];
    var after = zeros.nonNulls.length;
    final all = after;
    final slots = <_Slot>[];
    for (var start = 0, end = 0; start < text.length; start = end) {
      final zero = zeros[start];
      end = start + 1;
      while (zero == null && end < text.length && zeros[end] == null) {
        end++;
      }
      if (zero != null) after--;
      // Asked of the whole text, which knows about kerning and right-to-left scripts.
      final boxes = _text.getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: end));
      if (boxes.isEmpty) continue;
      final x = boxes.map((box) => box.left).reduce(math.min);
      slots.add(
        _Slot(
          zero != null ? (String.fromCharCode(zero), after) : (text.substring(start, end), after == all ? -1 : after),
          x: x,
          width: boxes.map((box) => box.right).reduce(math.max) - x,
          value: zero == null ? 0 : (text.codeUnitAt(start) - zero).toDouble(),
        ),
      );
    }
    return slots;
  }

  void _tick() {
    if (_config.controller.isCompleted) _moves = [];
    if (_width == _oldWidth && _moves.isNotEmpty) {
      markNeedsPaint();
    } else {
      markNeedsLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.controller.addListener(_tick);
  }

  @override
  void detach() {
    _config.controller.removeListener(_tick);
    super.detach();
  }

  @override
  void systemFontsDidChange() {
    _moves = [];
    _forget();
    super.systemFontsDidChange();
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  double _scale(BoxConstraints constraints) => math.min(
        1,
        math.min(
          _width == 0 ? 1 : constraints.maxWidth / _width,
          _text.height == 0 ? 1 : constraints.maxHeight / _text.height,
        ),
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(Size(_width, _text.height) * _scale(constraints));

  @override
  void performLayout() => size = computeDryLayout(constraints);

  @override
  double computeMinIntrinsicWidth(double height) => _width;

  @override
  double computeMaxIntrinsicWidth(double height) => _width;

  @override
  double computeMinIntrinsicHeight(double width) => _text.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _text.height;

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) =>
      _text.computeDistanceToActualBaseline(baseline) * _scale(constraints);

  @override
  double computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) =>
      _text.computeDistanceToActualBaseline(baseline) * _scale(constraints);

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final scale = _scale(constraints);
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    // In a box wider than the text, it starts where Text would.
    if (_config.direction == TextDirection.rtl) canvas.translate(size.width - _width * scale, 0);
    canvas.scale(scale);
    if (_moves.isEmpty) {
      _text.paint(canvas, Offset.zero);
    } else {
      final height = _text.height;
      // Letters may stick out at the sides.
      canvas.clipRect(Rect.fromLTRB(-height, 0, _width + height, height));
      for (final slot in _now()) {
        _paintSlot(canvas, slot, height);
      }
    }
    canvas.restore();
  }

  void _paintSlot(Canvas canvas, _Slot slot, double height) {
    if (slot.opacity <= 0) return;
    if (slot.opacity < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, math.min(1, slot.opacity)));
    }
    void draw(String text, double y) {
      final part = _parts[text] ??= _paint(text);
      const base = TextBaseline.alphabetic;
      final line = _text.computeDistanceToActualBaseline(base) - part.computeDistanceToActualBaseline(base);
      part.paint(canvas, Offset(slot.x + (slot.width - part.width) / 2, y + line));
    }

    final (run, _) = slot.key;
    final zero = run.length == 1 ? _zeroOf(run.codeUnitAt(0)) : null;
    if (zero == null) {
      draw(run, 0);
    } else {
      final digit = slot.value.floor(), past = slot.value - digit;
      draw(String.fromCharCode(zero + digit % 10), -past * height);
      if (past > 0) draw(String.fromCharCode(zero + (digit + 1) % 10), (1 - past) * height);
    }
    if (slot.opacity < 1) canvas.restore();
  }
}

extension on _Digits {
  _Digits _with(String text) => _Digits(
        text: text,
        style: style,
        duration: duration,
        curve: curve,
        stagger: stagger,
        roll: roll,
        onEnd: onEnd,
        controller: controller,
        still: still,
        scaler: scaler,
        direction: direction,
        locale: locale,
      );
}
