import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:jekyllpress/core/models/app_config.dart';
import 'package:jekyllpress/core/models/blog_post.dart';
import 'package:jekyllpress/core/models/local_draft.dart';
import 'package:jekyllpress/core/providers/auth_provider.dart';
import 'package:jekyllpress/core/providers/config_provider.dart';
import 'package:jekyllpress/core/providers/deployment_provider.dart';
import 'package:jekyllpress/core/providers/drafts_provider.dart';
import 'package:jekyllpress/core/providers/posts_provider.dart';
import 'package:jekyllpress/core/providers/queue_provider.dart';
import 'package:jekyllpress/core/services/deployment_service.dart';
import 'package:jekyllpress/core/services/publish_queue_service.dart';
import 'package:jekyllpress/core/theme/app_theme.dart';
import 'package:jekyllpress/core/utils/site_profile.dart';
import 'package:jekyllpress/features/dashboard/presentation/dashboard_screen.dart';
import 'package:jekyllpress/features/editor/presentation/editor_screen.dart';
import 'package:jekyllpress/l10n/l10n.dart';

import 'fakes.dart';

class _Offline extends AuthNotifier {
  @override
  AuthState build() => const AuthOfflineAuthenticated();
}

class _Repository extends ConfigNotifier {
  _Repository(this.config);
  final AppConfig config;

  @override
  ConfigState build() => ConfigLoaded(config);
}

class _Cache extends PostsNotifier {
  _Cache(this.posts);
  final List<BlogPost> posts;

  @override
  PostsState build() => PostsLoaded(posts: posts);
}

class _Queue extends PublishQueueNotifier {
  _Queue(this.items);
  final List<QueuedPublish> items;

  @override
  List<QueuedPublish> build() => items;
}

class _EmptyBox extends Fake implements Box<Map> {}

class _Drafts extends Fake implements Box<LocalDraft> {
  _Drafts(this.values);

  @override
  final List<LocalDraft> values;

  @override
  LocalDraft? get(dynamic key, {LocalDraft? defaultValue}) =>
      values.where((draft) => draft.id == key).firstOrNull ?? defaultValue;
}

BlogPost _post(String path, String title, {String? fields, String body = ''}) =>
    BlogPost(
      filePath: path,
      fileName: path.split('/').last,
      sha: 'sha-$path',
      title: title,
      date: '2026-10-23',
      rawFrontmatter: 'title: $title\n${fields ?? ''}',
      bodyContent: body,
    );

final _site = AppConfig(
  repoOwner: 'GaneshApp',
  repoName: 'ganeshapp.github.io',
);
final _blog = _post('_posts/2026-10-23-weekend.md', 'A weekend away');
final _issue = _post(
  '_roundup/2026-W43.md',
  'Week 43',
  fields: 'permalink: /roundup/2026-W43/',
  body:
      '[A short](https://youtube.com/shorts/FRxrnyYaNuc)\n\n'
      '<div class="roundup-video" data-youtube-shape="portrait">\n'
      '<iframe src="https://www.youtube-nocookie.com/embed/FRxrnyYaNuc"></iframe>\n'
      '</div>\n\nA note about the clip.',
);
final _pages = [
  _blog,
  _post('now.md', 'Now', body: '## Reading\n\nA new novel.'),
  _post('_projects/atlas.md', 'Atlas', fields: 'excerpt_text: Travel maps'),
  _post('_wiki/notes.md', 'Notes', fields: 'tags: [writing, tools]'),
  _post('_wiki/shoes.md', 'Shoes', fields: 'tags: [running]'),
  _post('wiki/index.md', 'Index'),
  _issue,
  _post('_drafts/unpublished.md', 'An idea'),
];

Future<void> _open(
  WidgetTester tester, {
  AppConfig? config,
  List<BlogPost>? pages,
  List<LocalDraft> drafts = const [],
  List<QueuedPublish> queue = const [],
  Size size = const Size(360, 760),
}) async {
  tester.platformDispatcher.nativeSpellCheckServiceDefinedTestValue = true;
  addTearDown(tester.platformDispatcher.clearNativeSpellCheckServiceDefined);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authNotifierProvider.overrideWith(_Offline.new),
        configNotifierProvider.overrideWith(() => _Repository(config ?? _site)),
        postsNotifierProvider.overrideWith(() => _Cache(pages ?? _pages)),
        draftsBoxProvider.overrideWithValue(_Drafts(drafts)),
        publishQueueNotifierProvider.overrideWith(() => _Queue(queue)),
        deploymentProvider.overrideWith(
          (_) => DeploymentNotifier(
            config: null,
            box: _EmptyBox(),
            service: DeploymentService(api: offlineDio()),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const DashboardScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phone sections separate blog, projects, wiki, drafts and Now', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('gapp.in'), findsOneWidget);
    expect(find.byTooltip('Search gapp.in'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Albums'), findsOneWidget);
    expect(find.text('New post'), findsOneWidget);
    expect(find.text('A weekend away'), findsOneWidget);
    expect(find.text('Week 43'), findsNothing);
    expect(find.text('Atlas'), findsNothing);
    expect(find.text('An idea'), findsNothing);

    await _tap(tester, 'Projects');
    expect(find.text('Atlas'), findsOneWidget);
    expect(find.text('Travel maps'), findsOneWidget);
    expect(find.text('New project'), findsOneWidget);
    expect(find.text('A weekend away'), findsNothing);
    await tester.tap(find.byTooltip('Filter this section'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('No matches.'), findsOneWidget);

    await _tap(tester, 'Wiki');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('New page'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Wiki index')).dy,
      lessThan(tester.getTopLeft(find.text('Notes')).dy),
    );
    await tester.tap(find.byTooltip('Filter by tag'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'writing'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Shoes'), findsNothing);
    expect(find.text('Wiki index'), findsNothing);

    await _tap(tester, 'Drafts (1)');
    expect(find.text('An idea'), findsOneWidget);
    expect(find.text('Notes'), findsNothing);

    await _tap(tester, 'Now');
    expect(find.text('Edit Now'), findsOneWidget);
    expect(find.text('A new novel.', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Filter this section'), findsNothing);
    await _tap(tester, 'Edit Now');
    final editor = tester.widget<EditorScreen>(find.byType(EditorScreen));
    expect(editor.post?.filePath, 'now.md');
    expect(find.byTooltip('Edit sections'), findsOneWidget);
  });

  testWidgets('desktop opens a Roundup issue only in the reader', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await _open(tester, size: const Size(1200, 800));
      expect(find.widgetWithText(ListTile, 'Roundup'), findsOneWidget);
      await _tap(tester, 'Roundup');
      expect(find.text(roundupReadOnly), findsOneWidget);
      expect(find.text('A weekend away'), findsNothing);
      expect(find.text('New post'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      await _tap(tester, 'Week 43');
      final reader = tester.widget<Markdown>(find.byType(Markdown));
      expect(reader.data, contains(roundupReadOnly));
      expect(reader.data, contains('A note about the clip.'));
      expect(reader.data, contains('[A short]'));
      expect(reader.data, isNot(contains('<iframe')));
      expect(find.byType(EditorScreen), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('View on gapp.in'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(roundupReadOnly), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('a legacy Roundup draft cannot reopen the editor', (
    tester,
  ) async {
    final draft = LocalDraft.fromExistingPost(
      id: 'draft_edit_2026-W43.md',
      title: 'Old issue draft',
      bodyContent: 'Old text',
      sha: _issue.sha!,
      fileName: _issue.fileName!,
      filePath: _issue.filePath,
      date: _issue.date,
    );
    await _open(tester, drafts: [draft]);
    await _tap(tester, 'Drafts (2)');
    await _tap(tester, 'Old issue draft');
    expect(find.text(roundupReadOnly), findsOneWidget);
    expect(find.byType(EditorScreen), findsNothing);
  });

  testWidgets('a failed Roundup upload cannot reopen the editor', (
    tester,
  ) async {
    final item = QueuedPublish(
      id: 'old-issue',
      type: QueuedPublish.typeUpdate,
      title: _issue.title,
      bodyContent: _issue.bodyContent,
      originalPath: _issue.filePath,
      createdAt: DateTime(2026, 10, 23),
      attempts: QueuedPublish.maxAttempts,
    );
    await _open(tester, queue: [item]);
    await tester.tap(find.textContaining(_issue.title));
    await tester.pumpAndSettle();
    expect(find.text(roundupReadOnly), findsOneWidget);
    expect(find.byType(EditorScreen), findsNothing);
  });

  for (final (section, action, directory) in [
    ('Projects', 'New project', '_projects'),
    ('Wiki', 'New page', '_wiki'),
  ]) {
    testWidgets('$action opens the correct collection editor', (tester) async {
      await _open(tester);
      await _tap(tester, section);
      await _tap(tester, action);
      final editor = tester.widget<EditorScreen>(find.byType(EditorScreen));
      expect(editor.post, isNull);
      expect(editor.newDirectory, directory);
      expect(find.byTooltip('Page details'), findsOneWidget);
    });
  }

  testWidgets('an unrelated site can still edit its own _roundup collection', (
    tester,
  ) async {
    await _open(
      tester,
      config: AppConfig(
        repoOwner: 'other',
        repoName: 'other.github.io',
        activeContentDir: '_roundup',
        contentDirs: ['_posts', '_roundup'],
      ),
      pages: [
        _issue.copyWith(bodyContent: 'A normal page in another repository.'),
      ],
      size: const Size(960, 760),
    );
    await _tap(tester, _issue.title);
    final editor = tester.widget<EditorScreen>(find.byType(EditorScreen));
    expect(editor.post?.filePath, _issue.filePath);
    expect(find.text(roundupReadOnly), findsNothing);
  });

  for (final repository in [
    _site.copyWith(repoOwner: 'other', siteUrl: 'https://www.gapp.in'),
    _site.copyWith(repoName: 'other'),
  ]) {
    testWidgets(
      '${repository.repoOwner}/${repository.repoName} uses the standard dashboard',
      (tester) async {
        await _open(
          tester,
          config: repository,
          pages: [_blog],
          size: const Size(360, 800),
        );
        expect(find.byType(TabBar), findsOneWidget);
        expect(find.text('Published'), findsOneWidget);
        expect(find.text('A weekend away'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byTooltip('Search posts'), findsOneWidget);
        expect(find.byTooltip('Search gapp.in'), findsNothing);
        expect(find.text('Roundup'), findsNothing);
        expect(find.text('Projects'), findsNothing);
        expect(find.text('Albums'), findsNothing);
        await _tap(tester, 'Drafts');
        expect(find.text('No drafts yet'), findsOneWidget);
      },
    );
  }
}
