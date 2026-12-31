import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/external_url.dart';
import 'index_dialog.dart';
import 'site_index.dart';

export 'site_index.dart' show SiteEntry, siteIndex;

/// In dashboard mode the caller decides which pages can be edited.
/// The external-link action always opens the published URL.
Future<SiteEntry?> showSitePicker(
  BuildContext context, {
  String query = '',
  bool insert = true,
  bool unlinked = false,
  String? backlinksTo,
  PublicIndex<SiteEntry>? index,
}) => showDialog<SiteEntry>(
  context: context,
  useSafeArea: false,
  builder:
      (_) => _SitePicker(
        query: query,
        insert: insert,
        unlinked: unlinked,
        backlinksTo: backlinksTo,
        index: index ?? siteIndex,
      ),
);

class _SitePicker extends StatefulWidget {
  const _SitePicker({
    required this.query,
    required this.insert,
    required this.unlinked,
    required this.backlinksTo,
    required this.index,
  });

  final String query;
  final bool insert;
  final bool unlinked;
  final String? backlinksTo;
  final PublicIndex<SiteEntry> index;

  @override
  State<_SitePicker> createState() => _SitePickerState();
}

class _SitePickerState extends State<_SitePicker> {
  late final _search = TextEditingController(text: widget.query);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final links = widget.backlinksTo;
    return IndexDialog<SiteEntry>(
      title:
          widget.unlinked
              ? 'Unlinked wiki pages'
              : links != null
              ? 'Pages linking here'
              : widget.insert
              ? 'Insert a link'
              : 'Search gapp.in',
      index: widget.index,
      builder: (pages) {
        final results = SiteEntry.search(
          widget.unlinked ? SiteEntry.unlinkedWiki(pages) : pages,
          _search.text,
          backlinksTo: links,
        );
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _search,
                autofocus: links == null,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: 'Search title, URL or text',
                  suffixIcon:
                      _search.text.isEmpty
                          ? null
                          : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () => setState(_search.clear),
                          ),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (results.isNotEmpty) Navigator.pop(context, results.first);
                },
              ),
            ),
            Expanded(
              child:
                  results.isEmpty
                      ? Center(
                        child: Text(
                          links != null && _search.text.isEmpty
                              ? 'No other pages link here yet.'
                              : 'No matching pages.',
                        ),
                      )
                      : ListView.builder(
                        key: ValueKey(_search.text),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final page = results[index];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 5,
                            ),
                            title: Text(
                              page.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  page.type,
                                  style: context.textTheme.labelMedium
                                      ?.copyWith(
                                        color: context.colorScheme.primary,
                                      ),
                                ),
                                Text(
                                  page.snippet(_search.text),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                            onTap: () => Navigator.pop(context, page),
                            trailing: IconButton(
                              tooltip: 'Open on gapp.in',
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 20,
                              ),
                              onPressed:
                                  () =>
                                      openExternalUrl(context, page.publicUrl),
                            ),
                          );
                        },
                      ),
            ),
          ],
        );
      },
    );
  }
}
