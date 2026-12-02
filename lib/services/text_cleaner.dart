class TextCleaner {
  static final RegExp _controlChars = RegExp(r'[\u0000-\u001F\u007F]');
  static final RegExp _controlCharsKeepNewline = RegExp(
    r'[\u0000-\u0009\u000B-\u001F\u007F]',
  );

  static String clean(String text, {bool disallowCjk = false}) {
    var cleaned = text.replaceAll('\uFFFD', ' ');
    cleaned = cleaned.replaceAll(_controlChars, ' ');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned;
  }

  /// Preserves line breaks and paragraph structure for chat bubbles.
  static String cleanChat(String text) {
    var cleaned = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    cleaned = cleaned.replaceAll('\uFFFD', ' ');
    cleaned = cleaned.replaceAll(_controlCharsKeepNewline, ' ');
    final lines = cleaned.split('\n').map((l) => l.trimRight()).toList();
    cleaned = lines.join('\n');
    cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return cleaned;
  }
}
