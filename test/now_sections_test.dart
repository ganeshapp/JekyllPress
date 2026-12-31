import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jekyllpress/features/editor/widgets/now_sections.dart';

void main() {
  const intro = '*(Last updated: Dec 2026)*  \n\n';
  const first = '## Where I am  \nHere  \nAnd there  \n\n';
  const second = '## Reading\nBooks\n### Fiction\n\n';
  const last = '## Learning\nPiano';

  test('round-trips headings, hard breaks, subheadings and final line', () {
    const source = '$intro$first$second$last';
    for (final text in [source, source.replaceAll('\n', '\r\n')]) {
      final page = NowSections.parse(text);
      expect(page.items.map((e) => e.title), [
        'Where I am',
        'Reading',
        'Learning',
      ]);
      expect(page.toMarkdown(), text);
    }
  });

  test('skips code fences, nested shorter delimiters and indented code', () {
    const source =
        '$first'
        '````markdown\n## Example\n```\n## In fence\n````\n'
        '~~~html\n## Still code\n~~~\n    ## Indented\n'
        '$second';
    final page = NowSections.parse(source);
    expect(page.items.map((e) => e.title), ['Where I am', 'Reading']);
    expect(page.toMarkdown(), source);
  });

  test('moving the final section keeps headings on separate lines', () {
    final page = NowSections.parse('$intro$first$last');
    final moved = page.items.removeLast();
    page.items.insert(0, moved);
    expect(page.toMarkdown(), '$intro$last\n\n$first');
    page.items.removeAt(0);
    page.items.first.title = 'New title';
    page.add('Another', 'With a list\n- one');
    expect(
      page.toMarkdown(),
      '$intro## New title  \nHere  \nAnd there  \n\n## Another\nWith a list\n- one\n\n',
    );
  });

  test('existing text before the first section is never dropped', () {
    final page = NowSections.parse('No headings');
    page.add('Heading', 'hello');
    expect(page.toMarkdown(), 'No headings\n\n## Heading\nhello\n\n');
    final empty = NowSections.parse('## Empty heading');
    expect(empty.toMarkdown(), '## Empty heading');
    empty.items.first.body = 'text';
    expect(empty.toMarkdown(), '## Empty heading\ntext');
  });

  testWidgets('edit, reorder and remove sections in a single draft', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.reset);
    String? draft;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  onPressed: () async {
                    draft = await showNowSections(
                      context,
                      '$intro$first$second$last',
                    );
                  },
                  child: const Text('Open'),
                ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Open'));
    await tap(find.text('Reading'));
    await tester.enterText(find.byType(TextField).last, 'Books  \nNovels');
    await tap(find.text('Done'));
    await tap(find.byTooltip('Manage Reading'));
    await tap(find.text('Move up'));
    await tap(find.byTooltip('Manage Learning'));
    await tap(find.text('Remove section'));
    await tap(find.byTooltip('Add section'));
    await tester.enterText(find.byType(TextField).first, 'Music');
    await tester.enterText(find.byType(TextField).last, 'Piano');
    await tester.pumpAndSettle();
    await tap(find.text('Done'));
    await tap(find.text('Apply changes'));
    expect(
      draft,
      '$intro## Reading\nBooks  \nNovels\n\n$first## Music\nPiano\n\n',
    );
  });
}
