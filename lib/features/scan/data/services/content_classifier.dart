import '../../domain/entities/analysis_status.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/http_url.dart';

class ContentClassifier {
  const ContentClassifier();

  ({ContentType type, AnalysisStatus status, Uri? url}) classify(String raw) {
    final text = raw.trim();
    final url = parseHttpUrl(text);
    if (url != null) {
      return (
        type: ContentType.httpUrl,
        status: AnalysisStatus.completed,
        url: url,
      );
    }
    if (_isPix(text)) {
      return (
        type: ContentType.pix,
        status: AnalysisStatus.unsupported,
        url: null,
      );
    }
    if (text.isEmpty ||
        RegExp(r'^https?(?:[:/]|$)', caseSensitive: false).hasMatch(text)) {
      return (
        type: ContentType.unknown,
        status: AnalysisStatus.inconclusive,
        url: null,
      );
    }
    final scheme = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*):').firstMatch(text);
    return (
      type: scheme == null ? ContentType.text : ContentType.unsupportedScheme,
      status: AnalysisStatus.unsupported,
      url: null,
    );
  }

  // Recognizes the TLV envelope and Pix GUI only. No CRC, key, recipient,
  // amount or transaction validation, and no URL extraction from a Pix code.
  bool _isPix(String text) {
    final fields = _tlv(text);
    if (fields == null ||
        fields['00'] != '01' ||
        fields.keys.last != '63' ||
        !RegExp(r'^[0-9a-fA-F]{4}$').hasMatch(fields['63'] ?? '')) {
      return false;
    }
    for (final field in fields.entries) {
      final id = int.parse(field.key);
      if (id >= 26 &&
          id <= 51 &&
          _tlv(field.value)?['00']?.toLowerCase() == 'br.gov.bcb.pix') {
        return true;
      }
    }
    return false;
  }

  Map<String, String>? _tlv(String text) {
    final fields = <String, String>{};
    var offset = 0;
    while (offset < text.length) {
      if (offset + 4 > text.length) return null;
      final header = text.substring(offset, offset + 4);
      if (!RegExp(r'^\d{4}$').hasMatch(header)) return null;
      final id = header.substring(0, 2);
      final length = int.parse(header.substring(2));
      offset += 4;
      if (fields.containsKey(id) || offset + length > text.length) return null;
      fields[id] = text.substring(offset, offset + length);
      offset += length;
    }
    return fields;
  }
}
