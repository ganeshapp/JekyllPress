import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:jekyllpress/core/models/app_config.dart';
import 'package:jekyllpress/core/models/local_draft.dart';
import 'package:jekyllpress/core/providers/config_provider.dart';
import 'package:jekyllpress/core/providers/drafts_provider.dart';
import 'package:jekyllpress/core/theme/app_theme.dart';
import 'package:jekyllpress/features/editor/presentation/editor_screen.dart';
import 'package:jekyllpress/l10n/l10n.dart';

class _Personal extends ConfigNotifier {
  @override
  ConfigState build() => ConfigLoaded(
    AppConfig(repoOwner: 'ganeshapp', repoName: 'ganeshapp.github.io'),
  );
}

class _DraftBox extends Fake implements Box<LocalDraft> {
  @override
  final List<LocalDraft> values = [];
  @override
  Future<void> put(dynamic key, LocalDraft value) async {
    values.removeWhere((item) => item.id == key);
    values.add(value);
  }
}

Future<_DraftBox> _open(
  WidgetTester tester,
  String directory, {
  LocalDraft? draft,
}) async {
  tester.platformDispatcher.nativeSpellCheckServiceDefinedTestValue = true;
  addTearDown(tester.platformDispatcher.clearNativeSpellCheckServiceDefined);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  final box = _DraftBox();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        configNotifierProvider.overrideWith(_Personal.new),
        draftsBoxProvider.overrideWithValue(box),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: EditorScreen(
          newDirectory: directory,
          resumeDraft: draft,
          key: ValueKey(draft?.id),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return box;
}

void main() {
  testWidgets(
    'project editor autosaves destination and metadata on narrow screens',
    (tester) async {
      final box = await _open(tester, '_projects');
      await tester.enterText(find.byType(TextField).first, 'Little app');
      await tester.tap(find.byTooltip('Page details'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Calculate estimates',
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(box.values.single.title, 'Little app');
      expect(box.values.single.siteFields, {
        'directory': '_projects',
        'excerpt_text': 'Calculate estimates',
      });
      expect(find.byTooltip('Insert from Glickr'), findsOneWidget);
      await _open(tester, '_projects', draft: box.values.single);
      await tester.tap(find.byTooltip('Page details'));
      await tester.pumpAndSettle();
      expect(find.text('Calculate estimates'), findsWidgets);
    },
  );
  testWidgets('wiki pages keep their destination and offer page fields', (
    tester,
  ) async {
    final box = await _open(tester, '_wiki');
    await tester.enterText(find.byType(TextField).first, 'Hiking');
    tester.view.viewInsets = const FakeViewPadding(bottom: 372);
    await tester.pumpAndSettle();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Page details'));
    await tester.pumpAndSettle();
    expect(find.text('Tags'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '/wiki/Hiking/');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    expect(box.values.single.siteFields, {
      'directory': '_wiki',
      'permalink': '/wiki/Hiking/',
    });
  });
}
