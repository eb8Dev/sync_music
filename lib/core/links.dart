/// Who sent an invite link, by their public id.
String? parseInviter(String input) => RegExp(r'[?&]f=([0-9a-f]{16})(?:$|&|#)').firstMatch(input.trim())?.group(1);

/// Finds a party code in whatever people paste, scan or tap: a bare code, an app link or an
/// invite URL. Returns null when there isn't one.
String? parsePartyCode(String input) {
  final text = input.trim();
  final link = RegExp(r'(?:/j/|/join/|^syncmusic://(?:join/)?)([A-Za-z0-9]{6})(?:$|[/?#])', caseSensitive: false).firstMatch(text);
  if (link != null) return link.group(1)!.toUpperCase();
  return RegExp(r'^[A-Za-z0-9]{6}$').hasMatch(text) ? text.toUpperCase() : null;
}
