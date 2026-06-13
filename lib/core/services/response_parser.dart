import 'dart:convert';

/// Result of parsing an Uly response into speakable text and data blocks.
class ParsedResponse {
  /// Narrative text safe for TTS (no JSON, no markdown artifacts, no separators).
  final String narrativeText;

  /// JSON blocks extracted silently for routing to Firestore/TimeArchitect.
  final List<Map<String, dynamic>> jsonBlocks;

  const ParsedResponse({
    required this.narrativeText,
    required this.jsonBlocks,
  });
}

/// Stateless parser that splits Uly mixed responses (text + JSON + separators).
///
/// Why: Uly's responses contain narrative text for TTS, JSON blocks for data
/// routing, and markdown separators (`---`) that would cause TTS artifacts.
class ResponseParser {
  ResponseParser._();

  /// Pattern matching fenced JSON code blocks: ```json ... ```
  static final RegExp _jsonBlockPattern = RegExp(
    r'```json\s*([\s\S]*?)\s*```',
    multiLine: true,
  );

  /// Pattern matching horizontal separators (3+ dashes/underscores/asterisks).
  static final RegExp _separatorPattern = RegExp(
    r'^[\s]*[-_*]{3,}[\s]*$',
    multiLine: true,
  );

  /// Pattern matching markdown formatting artifacts.
  static final RegExp _markdownPattern = RegExp(
    r'(\*{1,3}|#{1,6}\s|`{1,3})',
  );

  /// Pattern matching bullet point markers.
  static final RegExp _bulletPattern = RegExp(
    r'^[\s]*[•\-\*]\s',
    multiLine: true,
  );

  /// Parses a raw Uly response into speakable text and JSON data blocks.
  ///
  /// 1. Extracts all ```json ... ``` blocks → [ParsedResponse.jsonBlocks]
  /// 2. Strips JSON blocks, separators, and markdown from raw text
  /// 3. Cleans whitespace for natural TTS output → [ParsedResponse.narrativeText]
  static ParsedResponse parse(String raw) {
    final jsonBlocks = <Map<String, dynamic>>[];

    // 1. Extract and parse JSON blocks
    for (final match in _jsonBlockPattern.allMatches(raw)) {
      final jsonString = (match.group(1) ?? '').trim();
      if (jsonString.isEmpty) continue;

      try {
        final decoded = jsonDecode(jsonString);
        if (decoded is Map<String, dynamic>) {
          jsonBlocks.add(decoded);
        }
      } catch (_) {
        // Malformed JSON → skip silently
      }
    }

    // 2. Strip JSON blocks from text
    var narrative = raw.replaceAll(_jsonBlockPattern, '');

    // 3. Strip horizontal separators (--- / ___ / ***)
    narrative = narrative.replaceAll(_separatorPattern, '');

    // 4. Clean markdown formatting for natural speech
    narrative = narrative.replaceAll(_markdownPattern, '');

    // 5. Normalize bullets to spoken form
    narrative = narrative.replaceAll(_bulletPattern, '');

    // 6. Collapse excessive whitespace / newlines
    narrative = narrative
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');

    return ParsedResponse(
      narrativeText: narrative.trim(),
      jsonBlocks: jsonBlocks,
    );
  }

  /// Splits narrative text into paragraphs for streaming TTS.
  ///
  /// Enables speaking the first paragraph immediately while queueing the rest,
  /// reducing perceived latency.
  static List<String> toParagraphs(String narrativeText) {
    return narrativeText
        .split('\n\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
  }
}
