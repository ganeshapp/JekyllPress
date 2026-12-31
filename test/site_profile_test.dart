import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:jekyllpress/core/models/app_config.dart';
import 'package:jekyllpress/core/services/content_service.dart';
import 'package:jekyllpress/core/services/github_upload_service.dart';
import 'package:jekyllpress/core/services/publish_queue_service.dart';
import 'package:jekyllpress/core/utils/site_profile.dart';
import 'fakes.dart';

void main() {
  final config = AppConfig(
    repoOwner: 'ganeshapp',
    repoName: 'ganeshapp.github.io',
    activeContentDir: '_roundup',
  );
  const paths = [
    '_posts/post.md',
    '_drafts/post.md',
    '_wiki/post.md',
    '_projects/app.md',
    '_roundup/week.md',
    'wiki/index.md',
    'now.md',
  ];
  test(
    'one tree request selects the personal sections and two standalone pages',
    () async {
      final service = ContentService(
        dio: dioWithResponse(
          (_) => jsonResponse(
            jsonEncode({
              'tree': [
                for (final path in [
                  ...paths,
                  '_roundup/assets/x.png',
                  'wiki/other.md',
                  'README.md',
                ])
                  {'path': path, 'type': 'blob', 'sha': 'abc'},
              ],
            }),
            200,
          ),
        ),
      );
      expect(config.activeContentDir, '_posts');
      expect((await service.fetchPostsList(config)).map((f) => f.path), paths);
    },
  );
  test('truncated tree includes single file Contents responses', () async {
    final service = ContentService(
      dio: dioWithResponse((request) {
        if (request.path.contains('/git/trees/')) {
          return jsonResponse('{"truncated":true}', 200);
        }
        final path = request.path.split('/contents/').last;
        return jsonResponse(
          jsonEncode(
            path.endsWith('.md')
                ? {
                  'type': 'file',
                  'name': path.split('/').last,
                  'path': path,
                  'sha': 'abc',
                }
                : [],
          ),
          200,
        );
      }),
    );
    expect(
      (await service.fetchPostsList(config)).map((f) => f.path),
      unorderedEquals(['now.md', 'wiki/index.md']),
    );
  });
  test(
    'Roundup updates and deletes are refused even for old queued items',
    () async {
      var requests = 0;
      final service = GitHubUploadService(
        dio: dioWithResponse((_) {
          requests++;
          return jsonResponse('{}', 500);
        }),
      );
      for (final path in [
        '_roundup/2026.md',
        '/_roundup/week.md',
        '_posts/../_roundup/week.md',
      ]) {
        final put = await service.uploadPost(
          config: config,
          path: path,
          content: 'x',
          existingSha: 'abc',
          force: true,
        );
        final delete = await service.deleteFile(
          config: config,
          path: path,
          sha: 'abc',
        );
        expect((put as UploadFailure).message, roundupReadOnly);
        expect((delete as DeleteFailure).message, roundupReadOnly);
      }
      expect(requests, 0);
    },
  );
  test('Now updates just the month stamp and keeps hard breaks', () {
    const original = '*(Last updated: Jul 2025)*  \n\n## Books  \nText\n';
    final next = stampNow(original, DateTime(2026, 8));
    expect(next, original.replaceFirst('Jul 2025', 'Aug 2026'));
    expect(stampNow(next, DateTime(2026, 8)), next);
  });
  test(
    'deployment links follow standalone pages and custom collection URLs',
    () {
      expect(gappUrl(config, 'now.md', null), 'https://www.gapp.in/now/');
      expect(
        gappUrl(config, 'wiki/index.md', null),
        'https://www.gapp.in/wiki/',
      );
      expect(
        gappUrl(config, '_wiki/xyz.md', null, 'permalink: /wiki/AbC/'),
        'https://www.gapp.in/wiki/AbC/',
      );
      expect(
        gappUrl(config, '_projects/app.md', null),
        'https://www.gapp.in/projects/app/',
      );
    },
  );
  test('offline retries retain the collection, image and permalink', () {
    const selection = {
      'directory': '_projects',
      'teaser': '/assets/images/cat.jpg',
      'permalink': '/projects/Cats/',
    };
    final item = QueuedPublish(
      id: '001',
      type: QueuedPublish.typeCreate,
      title: 'a',
      bodyContent: 'b',
      createdAt: DateTime(2026),
      siteFields: selection,
    );
    final retry = QueuedPublish.fromMap(item.toMap()).copyWith(attempts: 2);
    expect(retry.siteFields, selection);
    expect(
      withPageMedia(retry.bodyContent, retry.siteFields),
      contains('/assets/images/cat.jpg'),
    );
    expect(
      QueuedPublish.fromMap(item.toMap()..remove('siteFields')).siteFields,
      isNull,
    );
  });
}
