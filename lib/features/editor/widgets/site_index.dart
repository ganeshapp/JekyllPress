import 'dart:convert';

import 'package:dio/dio.dart';

const siteOrigin = 'https://www.gapp.in';

// Use a separate client. Public indexes never need GitHub credentials.
final _client = Dio(
  BaseOptions(
    baseUrl: siteOrigin,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
  ),
);

/// Small, in-memory index shared by the dashboard and editor. Coalesce calls
/// when both are open and release failed requests immediately for retry.
class PublicIndex<T> {
  PublicIndex(this.fetch);

  factory PublicIndex.at(String path, T Function(Map<String, dynamic>) read) =>
      PublicIndex(() async {
        final response = await _client.get<String>(
          path,
          options: Options(responseType: ResponseType.plain),
        );
        final rows = jsonDecode(response.data!);
        if (rows is! List) throw const FormatException('Invalid site index');
        return rows.whereType<Map<String, dynamic>>().map(read).toList();
      });

  final Future<List<T>> Function() fetch;
  List<T>? _items;
  Future<List<T>>? _pending;
  DateTime? _loaded;

  Future<List<T>> load({bool refresh = false}) {
    if (_pending != null) return _pending!;
    if (!refresh &&
        _loaded != null &&
        DateTime.now().difference(_loaded!) < const Duration(minutes: 5)) {
      return Future.value(_items!);
    }
    return _pending = Future.sync(fetch)
        .then((items) {
          _loaded = DateTime.now();
          return _items = List<T>.unmodifiable(items);
        })
        .whenComplete(() => _pending = null);
  }
}

final siteIndex = PublicIndex<SiteEntry>.at('/search.json', SiteEntry.fromJson);
final albumIndex = PublicIndex<SiteAlbum>.at(
  '/albums/library.json',
  SiteAlbum.fromJson,
);

String _path(String path) {
  // Keep links rooted on the site. Encode spaces and parentheses so
  // Markdown destinations survive names such as "Busan (winter)".
  final uri = Uri.tryParse(path);
  if (!path.startsWith('/') ||
      uri == null ||
      uri.hasAuthority ||
      uri.hasScheme) {
    throw const FormatException('Expected a site-relative URL');
  }
  return uri.toString().replaceAll('(', '%28').replaceAll(')', '%29');
}

String _label(String value) => value
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAllMapped(RegExp(r'[\[\]\\*_\x60]'), (m) => '\\${m[0]}')
    .replaceAllMapped(RegExp(r'[<>{}]'), (m) => '&#${m[0]!.codeUnitAt(0)};');

class SiteEntry {
  SiteEntry.fromJson(Map<String, dynamic> row)
    : title = row['title'] as String? ?? row['url'] as String,
      type = row['type'] as String? ?? 'page',
      url = _path(row['url'] as String),
      content = row['content'] as String? ?? '',
      path = row['path'] as String?,
      links = (row['links'] as List? ?? []).whereType<String>().toList();

  final String title, type, url, content;
  final String? path;
  final List<String> links;

  String get publicUrl => '$siteOrigin$url';
  String get markdown => '[${_label(title)}]($url)';

  late final _title = title.toLowerCase();
  late final _url = url.toLowerCase();
  late final _body = content.toLowerCase();

  static Iterable<SiteEntry> unlinkedWiki(List<SiteEntry> pages) {
    final targets = {
      for (final source in pages)
        for (final link in source.links)
          if (link != source.url) link,
    };
    return pages.where(
      (page) => page.type == 'wiki' && !targets.contains(page.url),
    );
  }

  /// Prefer the page itself before pages that happen to mention its name.
  static List<SiteEntry> search(
    Iterable<SiteEntry> entries,
    String query, {
    String? backlinksTo,
  }) {
    final term = query.trim().toLowerCase();
    final exact = <SiteEntry>[], titles = <SiteEntry>[], rest = <SiteEntry>[];
    for (final e in entries) {
      if (backlinksTo != null &&
          (e.url == backlinksTo || !e.links.contains(backlinksTo))) {
        continue;
      }
      if (term.isEmpty || e._title == term) {
        exact.add(e);
      } else if (e._title.contains(term)) {
        titles.add(e);
      } else if (e._url.contains(term) || e._body.contains(term)) {
        rest.add(e);
      }
    }
    return [...exact, ...titles, ...rest];
  }

  String snippet(String query) {
    final term = query.trim().toLowerCase();
    final at = term.isEmpty ? -1 : _body.indexOf(term);
    if (at < 0) return url;
    final start = at <= 34 ? 0 : at - 34;
    final end = (at + term.length + 90).clamp(start, content.length);
    return '${start > 0 ? '…' : ''}${content.substring(start, end)}${end < content.length ? '…' : ''}';
  }
}

class AlbumPhoto {
  AlbumPhoto.fromJson(Map<String, dynamic> row)
    : url = _path(row['url'] as String),
      caption = (row['caption'] as String? ?? '').trim();

  final String url, caption;
  String get publicUrl => '$siteOrigin$url';
  String get markdown => '![${_label(caption)}]($url)';
}

class SiteAlbum {
  SiteAlbum.fromJson(Map<String, dynamic> row)
    : title = row['title'] as String,
      url = _path(row['url'] as String),
      summary = row['summary'] as String? ?? '',
      cover = row['cover'] == null ? null : _path(row['cover'] as String),
      images =
          (row['images'] as List)
              .whereType<Map<String, dynamic>>()
              .map(AlbumPhoto.fromJson)
              .toList();

  final String title, url, summary;
  final String? cover;
  final List<AlbumPhoto> images;

  String get publicUrl => '$siteOrigin$url';
  String get markdown => '[${_label(title)}]($url)';
  String get coverMarkdown =>
      cover == null
          ? markdown
          : '[![${_label(title)}]($cover)]($url)\n\n$markdown';
}
