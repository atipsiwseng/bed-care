final _bedCode = RegExp(r'^[A-Z0-9_-]{1,32}$');

String? parseBedCode(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final direct = _clean(text);
  if (direct != null) return direct;
  final uri = Uri.tryParse(text);
  if (uri == null) return null;
  final fromQuery = uri.queryParameters['bed'] ?? uri.queryParameters['code'];
  if (fromQuery != null) {
    final code = _clean(fromQuery);
    if (code != null) return code;
  }
  if (uri.pathSegments.isEmpty) return null;
  return _clean(uri.pathSegments.last);
}

String? _clean(String value) {
  final code = value.trim().toUpperCase();
  if (!_bedCode.hasMatch(code)) return null;
  return code;
}
