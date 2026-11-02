import 'package:flutter/services.dart';

/// Removes the standalone spacing accents that the iOS simulator (with a
/// Mac hardware keyboard) can insert in front of the accented letter they
/// were meant to compose with — typing "ó" on that setup can yield "´ó",
/// with the raw accent kept as text before the properly composed letter.
///
/// Only a spacing accent **directly followed by a letter** is dropped, so
/// legitimate standalone uses of these characters are left untouched, and
/// on correctly-behaving keyboards (real devices, software keyboard) this
/// formatter is a no-op: the composited letter arrives alone.
///
/// Applied to every free-text field of the app (Ask AI chat, search,
/// title editing).
class DeadKeySanitizingFormatter extends TextInputFormatter {
  /// Spacing acute/grave/diaeresis/circumflex/tilde right before a Latin
  /// letter (plain or precomposed-accented).
  static final RegExp _orphanAccent = RegExp(
    '[\u00B4\u0060\u00A8\u005E\u007E](?=[A-Za-z\u00C0-\u024F])',
  );

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(_orphanAccent, '');
    if (text.length == newValue.text.length) return newValue;

    // Shift the selection back over every removed character.
    final removed = newValue.text.length - text.length;
    final base = (newValue.selection.baseOffset - removed).clamp(
      0,
      text.length,
    );
    final extent = (newValue.selection.extentOffset - removed).clamp(
      0,
      text.length,
    );

    return TextEditingValue(
      text: text,
      selection: TextSelection(
        baseOffset: base,
        extentOffset: extent,
        affinity: newValue.selection.affinity,
        isDirectional: newValue.selection.isDirectional,
      ),
      // The text changed outside of any marked region — reset composing.
      composing: TextRange.collapsed(-1),
    );
  }
}
