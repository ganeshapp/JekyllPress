/// YouTube links -> the player embed JekyllPress inserts into posts.
library;

/// A recognised YouTube video; [start] is in seconds.
typedef YouTubeVideo = ({String id, bool isShort, int? start});

/// Only valid video ids may become part of the player URL.
final _idPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// Matched exactly, so look-alikes (notyoutube.com, youtube.com.evil.com)
/// never pass.
const _hosts = {'youtube.com', 'www.youtube.com', 'm.youtube.com'};

/// `youtube.com/<prefix>/<id>` paths
const _idPrefixes = {'shorts', 'embed', 'live'};

/// `90`, `90s`, `1m30s`, `1h2m3s`; digits capped so int.parse can't overflow
final _timePattern = RegExp(
  r'^(?:(\d{1,6})h)?(?:(\d{1,6})m)?(?:(\d{1,6})s?)?$',
);

/// Recognise a link to a single YouTube video (watch, youtu.be, shorts,
/// embed or live; scheme optional). Null for anything else.
YouTubeVideo? parseYouTubeUrl(String input) {
  try {
    final text = input.trim();
    final uri = Uri.tryParse(
      text.startsWith(RegExp('https?://', caseSensitive: false))
          ? text
          : 'https://$text',
    );
    if (uri == null || uri.userInfo.isNotEmpty) return null;

    final path = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    String? id;
    var isShort = false;
    if (uri.host == 'youtu.be' && path.length == 1) {
      id = path[0];
    } else if (const {
          'youtube-nocookie.com',
          'www.youtube-nocookie.com',
        }.contains(uri.host) &&
        path.length == 2 &&
        path.first == 'embed') {
      id = path.last;
    } else if (_hosts.contains(uri.host)) {
      if (path.length == 1 && path[0] == 'watch') {
        id = uri.queryParameters['v'];
      } else if (path.length == 2 && _idPrefixes.contains(path[0])) {
        id = path[1];
        isShort = path[0] == 'shorts';
      }
    }
    if (id == null || !_idPattern.hasMatch(id)) return null;

    final time = _timePattern.firstMatch(
      uri.queryParameters['t'] ?? uri.queryParameters['start'] ?? '',
    );
    int part(int group) => int.parse(time?.group(group) ?? '0');
    final start = part(1) * 3600 + part(2) * 60 + part(3);
    return (id: id, isShort: isShort, start: start > 0 ? start : null);
  } on FormatException {
    // pathSegments and queryParameters throw on malformed %-escapes
    return null;
  }
}

/// Accept elapsed seconds or a clock value (M:SS / H:MM:SS).
int? youTubeSeconds(String input) {
  final text = input.trim();
  if (text.isEmpty) return 0;
  if (!RegExp(r'^\d{1,6}(?::[0-5]\d){0,2}$').hasMatch(text)) return null;
  return text
      .split(':')
      .fold<int>(0, (value, part) => value * 60 + int.parse(part));
}

String youTubeTime(int seconds) {
  String pad(int n) => n.toString().padLeft(2, '0');
  final hours = seconds ~/ 3600;
  return '${hours > 0 ? '$hours:' : ''}${pad(seconds ~/ 60 % 60)}:${pad(seconds % 60)}';
}

// Encode punctuation that would be interpreted as Markdown, HTML or Liquid.
// Keep the caption outside the player so it also reads well without scripts.
String _encodeCaption(String text) => text
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAllMapped(
      RegExp(r'[&<>*_\[\]\\{}!~\x60]'),
      (m) => '&#${m[0]!.codeUnitAt(0)};',
    );

String _decodeCaption(String text) => text.replaceAllMapped(
  RegExp(r'&#(\d{1,3});'),
  (m) => String.fromCharCode(int.parse(m[1]!)),
);

/// Inline dimensions also work on sites without gapp.in's click-to-play script.
String youTubeEmbed(YouTubeVideo video, {bool? portrait, String caption = ''}) {
  if (!_idPattern.hasMatch(video.id)) {
    throw const FormatException('Invalid video id');
  }
  final vertical = portrait ?? video.isShort;
  final shape = vertical ? 'portrait' : 'landscape';
  final (size, dimensions) =
      vertical
          ? (
            'width="315" height="560"',
            'max-width: 360px; height: auto; aspect-ratio: 9 / 16',
          )
          : ('width="560" height="315"', 'height: auto; aspect-ratio: 16 / 9');
  final start = video.start == null ? '' : '?start=${video.start}';
  final note = _encodeCaption(caption);
  final marker = note.isEmpty ? '' : ' data-youtube-caption="true"';
  return '<div data-youtube-shape="$shape"$marker style="text-align: center;">\n'
      '  <iframe $size src="https://www.youtube-nocookie.com/embed/${video.id}$start" '
      'title="YouTube video player" '
      'style="width: 100%; $dimensions; border: 0; border-radius: 12px;" '
      'allow="accelerometer; autoplay; clipboard-write; encrypted-media; '
      'gyroscope; picture-in-picture; web-share" '
      'referrerpolicy="strict-origin-when-cross-origin" '
      'allowfullscreen loading="lazy"></iframe>\n'
      '</div>${note.isEmpty ? '' : '\n\n*$note*'}';
}

typedef YouTubeEmbedMatch =
    ({int start, int end, YouTubeVideo video, String caption});

// Recognise JekyllPress blocks, including pre-profile markup. Never consume
// surrounding prose or replace an arbitrary HTML component in the editor.
final _block = RegExp(
  r'<div (?:data-youtube-shape="(portrait|landscape)"( data-youtube-caption="true")? )?'
  r'style="text-align: center;">\s*<iframe [^>]*?src="([^"]+)"[^>]*></iframe>\s*</div>',
);
final _caption = RegExp(r'\r?\n\r?\n\*([^\r\n]*)\*(?=\r?\n|$)');

/// A caret within a player or selection contained in it edits just that block.
YouTubeEmbedMatch? youTubeEmbedAt(String text, int start, int end) {
  if (start < 0 || end < start || end > text.length) return null;
  // A selection made by whole lines can include the surrounding blank lines.
  // Use the trimmed selection to find the player, preserving those separators.
  if (start != end) {
    final selected = text.substring(start, end);
    final trimmed = selected.trim();
    if (trimmed.isEmpty) return null;
    start += selected.indexOf(trimmed);
    end = start + trimmed.length;
  }
  for (final match in _block.allMatches(text)) {
    if (match.start > start) break;
    final note =
        match[2] == null ? null : _caption.matchAsPrefix(text, match.end);
    final stop = note?.end ?? match.end;
    if (end > stop) continue;
    final parsed = parseYouTubeUrl(match[3]!);
    if (parsed == null) continue;
    final portrait =
        match[1] == 'portrait' ||
        (match[1] == null && match[0]!.contains('aspect-ratio: 9 / 16'));
    return (
      start: match.start,
      end: stop,
      video: (id: parsed.id, isShort: portrait, start: parsed.start),
      caption: _decodeCaption(note?[1] ?? ''),
    );
  }
  return null;
}
