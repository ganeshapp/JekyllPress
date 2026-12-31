import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import '../models/app_config.dart';
import 'frontmatter_parser.dart';

const roundupReadOnly = 'Roundup is read-only. Edit it in Glean.';
bool isRoundup(String? path) =>
    path != null &&
    p.posix.normalize('/$path/').split('/').contains('_roundup');

const siteCollections = {'_projects', '_wiki'};
const projectFields = {
  'excerpt_text',
  'teaser',
  'project_url',
  'source_url',
  'download_url',
};
Map<String, String> readPageFields(String? raw) =>
    FrontmatterParser.parse('---\n${raw ?? ''}\n---\n').extraFields;

String? collectionUrl(String path) {
  final dir = path.split('/').first;
  if (path == 'now.md') return '/now/';
  if (path == 'wiki/index.md') return '/wiki/';
  if (!siteCollections.contains(dir)) return null;
  return '/${dir.substring(1)}/${p.posix.basenameWithoutExtension(path)}/';
}

String? gappUrl(
  AppConfig config,
  String path,
  Map<String, String>? changes, [
  String? raw,
]) {
  if (!config.isGappSite) return null;
  final url =
      changes?['permalink'] ??
      readPageFields(raw)['permalink'] ??
      collectionUrl(path);
  if (url == null || !url.startsWith('/') || url.startsWith('//')) return null;
  return '${config.siteUrl}$url';
}

/// Only patch fields explicitly changed by the editor. Keep all other YAML,
/// including comments and collection-specific fields, in its original order.
String applyPageFields(
  String frontmatter,
  String path,
  Map<String, String>? changes, {
  bool creating = false,
}) {
  final dir = path.split('/').first;
  final allowed = {
    if (siteCollections.contains(dir)) ...['title', 'permalink'],
    if (dir == '_projects') ...projectFields,
    if (dir == '_posts' || dir == '_drafts') 'image',
  };
  final values = {
    if (creating && siteCollections.contains(dir))
      'permalink': collectionUrl(path)!,
    ...?changes,
  };
  var output = frontmatter;
  for (final field in values.entries) {
    final key = field.key;
    if (!allowed.contains(key)) continue;
    final value = field.value.trim();
    final line = value.isEmpty ? '' : '$key: ${jsonEncode(value)}\n';
    final pattern = RegExp(
      '^$key:[^\\n]*\\n(?:[ \\t]+[^\\n]*\\n)*',
      multiLine: true,
    );
    if (pattern.hasMatch(output)) {
      output = output.replaceFirst(pattern, line);
    } else if (line.isNotEmpty) {
      final end = output.lastIndexOf('\n---');
      output = output.replaceRange(end + 1, end + 1, line);
    }
  }
  return output;
}

String stampNow(String body, DateTime date) {
  final stamp =
      '*(Last updated: ${DateFormat('MMM yyyy', 'en_US').format(date)})*';
  final pattern = RegExp(r'^\*\(Last updated: [^\n]*?\)\*', multiLine: true);
  return pattern.hasMatch(body)
      ? body.replaceFirst(pattern, stamp)
      : '$stamp  \n\n$body';
}

String withPageMedia(String body, Map<String, String>? fields) =>
    [body, fields?['image'] ?? '', fields?['teaser'] ?? ''].join('\n');
