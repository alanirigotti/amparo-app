/// Syntax eligibility only; this does not establish trust in the destination.
Uri? parseHttpUrl(String value) {
  final text = value.trim();
  if (text.isEmpty ||
      RegExp(r'[\s\\\x00-\x1f\x7f]').hasMatch(text) ||
      RegExp(r'%(?![0-9a-fA-F]{2})').hasMatch(text)) {
    return null;
  }
  try {
    final uri = Uri.tryParse(text);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        !uri.hasAuthority ||
        uri.host.isEmpty) {
      return null;
    }
    // Preserve international hostnames, while rejecting encoded delimiters
    // and whitespace that Uri.tryParse alone may accept in an authority.
    final decodedHost = Uri.decodeComponent(uri.host);
    if (RegExp(r'[\s\\/@?#%\x00-\x1f\x7f]').hasMatch(decodedHost)) {
      return null;
    }
    if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) return null;
    return uri;
  } on FormatException {
    return null;
  }
}
