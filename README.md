# digit_roll

Text whose digits roll to their new value, for balances and prices. One widget, no dependencies.

[![CI](https://github.com/edura-labs/digit_roll/actions/workflows/ci.yml/badge.svg)](https://github.com/edura-labs/digit_roll/actions/workflows/ci.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](https://github.com/edura-labs/digit_roll/blob/main/LICENSE)

```dart
DigitRoll('₦ 248,500.00', style: Theme.of(context).textTheme.headlineMedium)
```

Build it with new text, and it rolls there: up when the number grows, down when it shrinks.

## What it does

- **Takes text, not a number.** Format it as you do now, with `intl` or anything else. Any currency, separators and
  sign work, and so do Arabic, Persian, Hindi, Bengali and other digits, from right to left too.
- **Looks exactly like `Text`** when it is still, in any font.
- **Keeps digits in their place.** From 999 to 1,000 the nines roll over, and the 1 and the comma come in before them.
- **Carries on** from where the digits are when the number changes halfway.
- **Never cuts an amount off.** With too little room, the text gets smaller.
- **Reads well.** A screen reader hears the whole new number, not digits going by.
- **Respects reduced motion.** With that setting on, the new number just shows.

## Use

`duration` and `curve` change how it rolls. `semanticsLabel` is what a screen reader says instead of the text.

Text styles and colours come from `DefaultTextStyle`, as for `Text`. A colour can change during a roll, such as to
green while a price rises:

```dart
DigitRoll(price, style: TextStyle(color: rising ? Colors.green : null))
```

## Good to know

- **Keep the number of decimals the same.** Digits are lined up from the end, so from 9.5 to 9.25 they shift.
- **One line only.** It does not wrap, and the text cannot be selected.
- **In most fonts a 1 is narrower than an 8**, so the text can change width a little as it rolls. For digits of one
  width, use `fontFeatures: [FontFeature.tabularFigures()]` in the style.
- A minus sign before or after the number makes it count as negative. Brackets, as in (5.00), do not.
- The first text shows at once. To roll in when a page opens, build it with zeros first.

Works on Android, iOS, web, macOS, Windows and Linux, with Flutter 3.27 and later.
