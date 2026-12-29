## 0.2.0

- `stagger` lets the digits land one after another.
- `roll` picks the direction, and `onEnd` tells when the digits have landed.
- The README shows recordings from the iPhone simulator, in light and dark mode.

## 0.1.0

First release.

- `DigitRoll` shows a line of text whose digits roll to their new value, up when the number grows and down when it
  shrinks.
- Takes text that is already formatted, in any currency, locale or script with digits of its own.
- Digits keep their place when the number gets longer, and a change halfway carries on from where they are.
- Looks exactly like `Text` when it is still, and shrinks to fit.
- Screen readers hear the whole number, and nothing rolls when the person has asked for reduced motion.
- Works on Android, iOS, web, macOS, Windows and Linux.
