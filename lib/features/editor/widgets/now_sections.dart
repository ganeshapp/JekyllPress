import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Everything before the first ## heading (including the update stamp) stays
/// intact. The caller still owns the Markdown draft and publication.
Future<String?> showNowSections(BuildContext context, String body) =>
    showDialog<String>(
      context: context,
      builder: (_) => _SectionList(page: NowSections.parse(body)),
    );

class NowSection {
  NowSection(
    this.title,
    this.body, {
    String headingPrefix = '## ',
    String headingSuffix = '',
    String lineBreak = '\n',
    String ending = '\n\n',
  }) : _prefix = headingPrefix,
       _suffix = headingSuffix,
       _lineBreak = lineBreak,
       _ending = ending;

  String title;
  String body;
  final String _prefix, _suffix, _lineBreak, _ending;

  String get markdown {
    final separator = _lineBreak.isEmpty && body.isNotEmpty ? '\n' : _lineBreak;
    return '$_prefix$title$_suffix$separator$body$_ending';
  }
}

/// Preserve the raw heading whitespace and section separators. In particular,
/// a trailing double space in a Markdown paragraph is a deliberate hard break.
class NowSections {
  NowSections._(this.intro, this.items, this._newline);
  final String intro;
  final List<NowSection> items;
  final String _newline;

  factory NowSections.parse(String source) {
    final headings = <Match>[];
    final heading = RegExp(
      r'^( {0,3}##[ \t]+)([^\r\n]*?)([ \t]*)(\r?\n|$)',
      multiLine: true,
    );
    final fence = RegExp(r'^ {0,3}(\x60{3,}|~{3,})(.*)$');
    String? open;
    for (final line in RegExp(
      r'^[^\r\n]+',
      multiLine: true,
    ).allMatches(source)) {
      final mark = fence.firstMatch(line[0]!);
      if (mark != null) {
        final run = mark[1]!;
        if (open == null) {
          open = run;
        } else if (run.startsWith(open) && mark[2]!.trim().isEmpty) {
          open = null;
        }
      } else if (open == null) {
        final match = heading.matchAsPrefix(source, line.start);
        if (match != null) headings.add(match);
      }
    }

    final items = <NowSection>[];
    for (var i = 0; i < headings.length; i++) {
      final h = headings[i];
      final end =
          i + 1 < headings.length ? headings[i + 1].start : source.length;
      final raw = source.substring(h.end, end);
      final ending = RegExp(r'(?:\r?\n)+$').firstMatch(raw)?[0] ?? '';
      items.add(
        NowSection(
          h[2]!,
          raw.substring(0, raw.length - ending.length),
          headingPrefix: h[1]!,
          headingSuffix: h[3]!,
          lineBreak: h[4]!,
          ending: ending,
        ),
      );
    }
    return NowSections._(
      headings.isEmpty ? source : source.substring(0, headings.first.start),
      items,
      source.contains('\r\n') ? '\r\n' : '\n',
    );
  }

  void add(String title, String body) {
    items.add(
      NowSection(title, body, lineBreak: _newline, ending: _newline * 2),
    );
  }

  String toMarkdown() {
    final result = StringBuffer(intro);
    var previous = intro;
    for (final section in items) {
      if (previous.isNotEmpty && !previous.endsWith('\n')) {
        result.write(_newline * 2);
      }
      previous = section.markdown;
      result.write(previous);
    }
    return result.toString();
  }
}

class _SectionList extends StatefulWidget {
  const _SectionList({required this.page});
  final NowSections page;

  @override
  State<_SectionList> createState() => _SectionListState();
}

class _SectionListState extends State<_SectionList> {
  List<NowSection> get _sections => widget.page.items;

  Future<void> _edit([NowSection? section]) async {
    final result = await showDialog<({String title, String body})>(
      context: context,
      builder: (_) => _SectionEditor(section),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (section == null) {
        widget.page.add(result.title, result.body);
      } else {
        section.title = result.title;
        section.body = result.body;
      }
    });
  }

  void _move(int from, int to) {
    setState(() {
      final item = _sections.removeAt(from);
      _sections.insert(to, item);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: SizedBox(
        width: 620,
        height: 600,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Now sections',
                      style: context.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Add section',
                    onPressed: () => _edit(),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
            if (_sections.isEmpty)
              Expanded(
                child: Center(
                  child: OutlinedButton(
                    onPressed: () => _edit(),
                    child: const Text('Add a section'),
                  ),
                ),
              )
            else
              Expanded(
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  onReorder: (from, to) => _move(from, to > from ? to - 1 : to),
                  itemCount: _sections.length,
                  itemBuilder: (context, index) {
                    final item = _sections[index];
                    return ListTile(
                      key: ObjectKey(item),
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_handle_rounded),
                      ),
                      contentPadding: const EdgeInsets.only(left: 18, right: 8),
                      title: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        item.body.trimLeft(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _edit(item),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Manage ${item.title}',
                        itemBuilder:
                            (_) => [
                              if (index > 0)
                                const PopupMenuItem(
                                  value: 'up',
                                  child: Text('Move up'),
                                ),
                              if (index < _sections.length - 1)
                                const PopupMenuItem(
                                  value: 'down',
                                  child: Text('Move down'),
                                ),
                              const PopupMenuItem(
                                value: 'remove',
                                child: Text('Remove section'),
                              ),
                            ],
                        onSelected: (value) {
                          if (value == 'remove') {
                            setState(() => _sections.removeAt(index));
                          } else {
                            _move(index, index + (value == 'up' ? -1 : 1));
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed:
                        () => Navigator.pop(context, widget.page.toMarkdown()),
                    child: const Text('Apply changes'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionEditor extends StatefulWidget {
  const _SectionEditor(this.section);
  final NowSection? section;

  @override
  State<_SectionEditor> createState() => _SectionEditorState();
}

class _SectionEditorState extends State<_SectionEditor> {
  late final _title = TextEditingController(text: widget.section?.title);
  late final _body = TextEditingController(text: widget.section?.body);

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.section == null ? 'New section' : 'Edit section'),
    insetPadding: const EdgeInsets.all(12),
    scrollable: true,
    content: SizedBox(
      width: 580,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            autofocus: widget.section == null,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Heading'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _body,
            minLines: 5,
            maxLines: 14,
            decoration: const InputDecoration(
              labelText: 'Markdown',
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed:
            _title.text.trim().isEmpty
                ? null
                : () {
                  Navigator.pop(context, (
                    title: _title.text.trim(),
                    body: _body.text,
                  ));
                },
        child: const Text('Done'),
      ),
    ],
  );
}
