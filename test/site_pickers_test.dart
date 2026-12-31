import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jekyllpress/core/theme/app_theme.dart';
import 'package:jekyllpress/features/editor/widgets/album_picker.dart';
import 'package:jekyllpress/features/editor/widgets/site_index.dart';
import 'package:jekyllpress/features/editor/widgets/site_picker.dart';
import 'package:jekyllpress/features/editor/widgets/youtube_dialog.dart';
import 'package:jekyllpress/l10n/l10n.dart';

final _wiki = SiteEntry.fromJson({
  'title': 'Running',
  'type': 'wiki',
  'url': '/wiki/Running/',
  'path': '_wiki/Running.md',
  'links': ['/wiki/Running/'],
});
final _page = SiteEntry.fromJson({
  'title': 'My [old] post',
  'type': 'blog · 2026',
  'url': '/blog/old-post/',
  'path': '_posts/2026-09-20-old-post.md',
  'links': ['/wiki/Running/'],
  'content': 'See my running notebook.',
});

final _album = SiteAlbum.fromJson({
  'title': 'Hill walk',
  'url': '/albums/hill-walk/',
  'cover': '/assets/albums/hill_walk/0001.jpg',
  'summary': null,
  'images': [
    {'url': '/assets/albums/hill_walk/0001.jpg', 'caption': 'First climb'},
    {'url': '/assets/albums/hill_walk/Day (2).jpg', 'caption': 'Top [view]'},
  ],
});

Future<void> _open(
  WidgetTester tester,
  void Function(BuildContext context) action, {
  Size size = const Size(360, 720),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Builder(
          builder:
              (context) => TextButton(
                onPressed: () => action(context),
                child: const Text('Open'),
              ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  test('self links do not count as backlinks to a wiki page', () {
    expect(SiteEntry.unlinkedWiki([_wiki]), [_wiki]);
    expect(SiteEntry.unlinkedWiki([_wiki, _page]), isEmpty);
  });
  test('search ranks exact titles and finds body matches and backlinks', () {
    final entries = [_page, _wiki];
    expect(SiteEntry.search(entries, 'RUNNING'), [_wiki, _page]);
    expect(SiteEntry.search(entries, 'notebook'), [_page]);
    expect(SiteEntry.search(entries, '', backlinksTo: _wiki.url), [_page]);
    expect(_wiki.publicUrl, 'https://www.gapp.in/wiki/Running/');
    expect(_page.markdown, r'[My \[old\] post](/blog/old-post/)');
  });

  test('album paths and captions become site-relative Markdown', () {
    expect(_album.markdown, '[Hill walk](/albums/hill-walk/)');
    expect(
      _album.coverMarkdown,
      '[![Hill walk](/assets/albums/hill_walk/0001.jpg)](/albums/hill-walk/)\n\n'
      '[Hill walk](/albums/hill-walk/)',
    );
    expect(
      _album.images.last.markdown,
      r'![Top \[view\]](/assets/albums/hill_walk/Day%20%282%29.jpg)',
    );
    final videos = SiteAlbum.fromJson({
      'title': 'Clips',
      'url': '/albums/clips/',
      'cover': null,
      'images': [],
    });
    expect(videos.coverMarkdown, videos.markdown);
    expect(videos.images, isEmpty);
  });

  test('never turns an external link into a site asset', () {
    for (final url in ['https://example.org/file', '//example.org/file']) {
      expect(() => AlbumPhoto.fromJson({'url': url}), throwsFormatException);
    }
  });

  test(
    'index shares in-flight calls, caches success and allows refresh',
    () async {
      var calls = 0;
      final index = PublicIndex<SiteEntry>(() async {
        calls++;
        if (calls == 1) throw const FormatException('temporarily unavailable');
        return [_page];
      });
      await expectLater(index.load(), throwsFormatException);
      final results = await Future.wait([index.load(), index.load()]);
      expect(results[0], same(results[1]));
      expect(await index.load(), same(results[0]));
      expect(calls, 2);
      await index.load(refresh: true);
      expect(calls, 3);
    },
  );

  testWidgets('typing in mobile search returns a wiki link', (tester) async {
    SiteEntry? picked;
    await _open(tester, (context) async {
      picked = await showSitePicker(
        context,
        index: PublicIndex(() async => [_page, _wiki]),
      );
    });
    await tester.enterText(find.byType(TextField), 'running');
    await tester.pump();
    await tester.tap(find.text('Running'));
    await tester.pumpAndSettle();
    expect(picked?.markdown, '[Running](/wiki/Running/)');
  });

  testWidgets('desktop search retries after a failed index download', (
    tester,
  ) async {
    var calls = 0;
    await _open(tester, (context) {
      showSitePicker(
        context,
        insert: false,
        backlinksTo: _wiki.url,
        index: PublicIndex(() async {
          if (++calls == 1) throw const FormatException('Unavailable');
          return [_page, _wiki];
        }),
      );
    }, size: const Size(1080, 720));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('My [old] post'), findsOneWidget);
    expect(find.text('Running'), findsNothing);
  });

  testWidgets('album insertion preserves selection order and captions', (
    tester,
  ) async {
    String? picked;
    await _open(tester, (context) async {
      picked = await showAlbumPicker(
        context,
        index: PublicIndex(() async => [_album]),
      );
    });
    await tester.tap(find.text('Hill walk'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Top [view]'));
    await tester.pump();
    await tester.tap(find.byTooltip('First climb'));
    await tester.pump();
    await tester.tap(find.text('Insert'));
    await tester.pumpAndSettle();
    expect(
      picked,
      '${_album.images.last.markdown}\n\n${_album.images.first.markdown}',
    );
  });

  testWidgets('single image mode returns a path without Markdown', (
    tester,
  ) async {
    String? picked;
    await _open(tester, (context) async {
      picked = await showAlbumPicker(
        context,
        singlePhoto: true,
        index: PublicIndex(() async => [_album]),
      );
    }, size: const Size(1080, 720));
    await tester.tap(find.text('Hill walk'));
    await tester.pumpAndSettle();
    expect(find.text('Album link'), findsNothing);
    await tester.tap(find.byTooltip('First climb'));
    await tester.pumpAndSettle();
    expect(picked, _album.cover);
  });

  testWidgets('portrait preview, manual orientation and start time', (
    tester,
  ) async {
    String? inserted;
    await _open(tester, (context) async {
      inserted = await showYouTubeDialog(context);
    });
    final fields = find.byType(TextField);
    await tester.enterText(
      fields.first,
      'https://youtube.com/shorts/aBcDeFgHiJk?t=1m30s',
    );
    await tester.pumpAndSettle();
    expect(find.text('Portrait · 9:16'), findsOneWidget);
    expect(find.text('01:30'), findsOneWidget);
    await tester.tap(find.text('Landscape'));
    await tester.pumpAndSettle();
    expect(find.text('Landscape · 16:9'), findsOneWidget);
    await tester.enterText(fields.at(1), '1:20');
    await tester.enterText(fields.last, 'A trip');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert'));
    await tester.pumpAndSettle();
    expect(inserted, contains('data-youtube-shape="landscape"'));
    expect(
      inserted,
      contains('youtube-nocookie.com/embed/aBcDeFgHiJk?start=80'),
    );
    expect(inserted, endsWith('*A trip*'));
  });
}
