part of 'dashboard_screen.dart';

enum _Section {
  blog('Blog', Icons.article_outlined, '_posts'),
  now('Now', Icons.today_outlined, 'now.md'),
  projects('Projects', Icons.work_outline, '_projects'),
  wiki('Wiki', Icons.menu_book_outlined, '_wiki'),
  roundup('Roundup', Icons.newspaper_outlined, '_roundup'),
  albums('Albums', Icons.photo_library_outlined, ''),
  drafts('Drafts', Icons.edit_note, '_drafts');

  const _Section(this.label, this.icon, this.path);
  final String label;
  final IconData icon;
  final String path;
  bool includes(BlogPost post) {
    final file = post.filePath;
    return file == path ||
        (file ?? '').startsWith('$path/') ||
        (this == wiki && file == 'wiki/index.md');
  }
}

extension _PersonalDashboard on _DashboardScreenState {
  Future<void> _duplicatePost(BlogPost post) async {
    final source = FrontmatterParser.parseFields(post.rawFrontmatter ?? '');
    final original = readPageFields(post.rawFrontmatter);
    final copy = LocalDraft.newDraft(
      id: 'draft_${DateTime.now().microsecondsSinceEpoch}',
      title: '${post.title} (copy)',
      bodyContent: post.bodyContent,
    ).copyWith(
      layout: source.layout,
      tags: source.tags,
      categories: source.categories,
      siteFields: {
        'directory': '_posts',
        if (original['image'] != null) 'image': original['image']!,
      },
    );
    await ref.read(draftsNotifierProvider.notifier).saveDraft(copy);
    if (mounted) _navigateToEditorWithDraft(copy);
  }

  Future<void> _searchSite({bool unlinked = false}) async {
    final hit = await showSitePicker(
      context,
      insert: false,
      unlinked: unlinked,
    );
    if (!mounted || hit == null) return;
    final matches = _allPosts(
      ref.read(postsNotifierProvider),
    ).where((p) => hit.path != null && p.filePath == hit.path);
    if (matches.isNotEmpty) {
      await _navigateToEditor(matches.first);
    } else {
      await _launchExternal(hit.publicUrl);
    }
  }

  Future<void> _readIssue(BlogPost post) async {
    // Glean emits HTML badges alongside the Markdown links. Keep the
    // readable text and expose the complete issue on the website.
    final body = post.bodyContent
        .replaceAll(
          RegExp(r'<a class="hn-discussion"[^>]*>.*?</a>', dotAll: true),
          '',
        )
        .replaceAll(RegExp(r'<iframe\b.*?</iframe>', dotAll: true), '')
        .replaceAll(
          RegExp(
            r'</?(?:div|figure|figcaption|span|picture|source|img)\b[^>]*>',
          ),
          '',
        );
    final config = (ref.read(configNotifierProvider) as ConfigLoaded).config;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder:
            (context) => Scaffold(
              appBar: AppBar(
                title: Text(post.title),
                actions: [
                  IconButton(
                    onPressed: () => _openPostUrl(post, config),
                    tooltip: 'View on gapp.in',
                    icon: const Icon(Icons.open_in_new),
                  ),
                ],
              ),
              body: DesktopContentWidth(
                child: Markdown(
                  data: '*$roundupReadOnly*\n\n$body',
                  selectable: true,
                  onTapLink: (_, href, __) {
                    if (href != null) {
                      openExternalUrl(
                        context,
                        Uri.parse(config.siteUrl).resolve(href).toString(),
                      );
                    }
                  },
                  sizedImageBuilder:
                      (image) => Image.network(
                        Uri.parse(
                          config.siteUrl,
                        ).resolveUri(image.uri).toString(),
                        errorBuilder: (_, __, ___) => Text(image.alt ?? ''),
                      ),
                ),
              ),
            ),
      ),
    );
  }

  Widget _personalContent(
    AppConfig config,
    PostsState state,
    DraftsState drafts,
    int count,
  ) {
    final all = _allPosts(state);
    final pages = all.where(_section.includes).toList();
    final message = switch (state) {
      PostsError(:final message) => message,
      PostsLoaded(:final syncError) => syncError,
      _ => null,
    };
    final busy =
        state is PostsLoading ||
        state is PostsInitial ||
        state is PostsLoaded && state.isRefreshing;
    final create = switch (_section) {
      _Section.blog => 'New post',
      _Section.projects => 'New project',
      _Section.wiki => 'New page',
      _ => null,
    };
    String label(_Section section) =>
        section == _Section.drafts && count > 0
            ? 'Drafts ($count)'
            : section.label;
    final wiki = _section == _Section.wiki;
    final tags = <BlogPost, List<String>>{
      if (wiki)
        for (final p in pages)
          p: FrontmatterParser.parseFields(p.rawFrontmatter ?? '').tags,
    };
    final choices = tags.values.expand((v) => v).toSet().toList()..sort();
    final tag = choices.contains(_wikiTag) ? _wikiTag : null;
    final visible =
        filterPostsByQuery(
          pages,
          _searchQuery,
        ).where((p) => !wiki || tag == null || tags[p]!.contains(tag)).toList();
    if (wiki) {
      visible.sort((a, b) {
        if (a.filePath == b.filePath) return 0;
        if (a.filePath == 'wiki/index.md') return -1;
        if (b.filePath == 'wiki/index.md') return 1;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    }
    final content = Column(
      children: [
        if (message != null) _buildSyncErrorBanner(message),
        if (busy) const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _section == _Section.drafts
                      ? label(_section)
                      : '${_section.label} · ${visible.length}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (wiki)
                PopupMenuButton<String>(
                  tooltip: tag ?? 'Filter by tag',
                  icon: Icon(
                    Icons.sell_outlined,
                    color: tag == null ? null : context.colorScheme.primary,
                  ),
                  onSelected: (value) {
                    if (value == '/unlinked/') {
                      _searchSite(unlinked: true);
                    } else {
                      _setTag(value.isEmpty ? null : value);
                    }
                  },
                  itemBuilder:
                      (_) => [
                        const PopupMenuItem(
                          value: '/unlinked/',
                          child: Text('No incoming links'),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(value: '', child: Text('All tags')),
                        for (final t in choices)
                          CheckedPopupMenuItem(
                            value: t,
                            checked: t == tag,
                            child: Text(t),
                          ),
                      ],
                ),
              if (_section != _Section.now)
                IconButton(
                  onPressed: _toggleSearch,
                  icon: Icon(
                    _isSearching ? Icons.search_off : Icons.filter_list,
                  ),
                  tooltip: 'Filter this section',
                ),
              if (create != null)
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  onPressed: () => _navigateToEditor(null, _section.path),
                  label: Text(create),
                ),
            ],
          ),
        ),
        if (wiki && tag != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 18),
              child: InputChip(
                label: Text(tag),
                onDeleted: () => _setTag(null),
              ),
            ),
          ),
        if (_section == _Section.roundup) const Text(roundupReadOnly),
        Expanded(
          child:
              _section == _Section.drafts
                  ? _buildDraftsContent(drafts, state, config)
                  : busy && pages.isEmpty
                  ? _buildLoadingView(_syncProgressLabel(state))
                  : RefreshIndicator(
                    onRefresh: _onRefresh,
                    child: ListView.builder(
                      key: PageStorageKey(_section),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 48),
                      itemCount: visible.isEmpty ? 1 : visible.length,
                      itemBuilder: (context, i) {
                        if (visible.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                pages.isEmpty
                                    ? 'No pages here yet.'
                                    : 'No matches.',
                              ),
                            ),
                          );
                        }
                        final page = visible[i];
                        if (_section == _Section.blog) {
                          return _buildPublishedPostCard(page, config);
                        }
                        return _pageRow(page, config, tags[page] ?? const []);
                      },
                    ),
                  ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= 760) {
          return Row(
            children: [
              SizedBox(
                width: 186,
                child: ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    for (final section in _Section.values)
                      ListTile(
                        selected: section == _section,
                        selectedTileColor: context.colorScheme.primaryContainer
                            .withAlpha(95),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: Icon(section.icon),
                        title: Text(label(section)),
                        onTap: () => _selectSection(section),
                      ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: content),
            ],
          );
        }
        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  for (final section in _Section.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        showCheckmark: false,
                        selected: section == _section,
                        label: Text(label(section)),
                        onSelected: (_) => _selectSection(section),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: content),
          ],
        );
      },
    );
  }

  Widget _pageRow(BlogPost page, AppConfig config, List<String> tags) {
    final now = page.filePath == 'now.md';
    final index = page.filePath == 'wiki/index.md';
    final fields = readPageFields(page.rawFrontmatter);
    final teaser = fields['teaser'];
    final caption = switch (_section) {
      _Section.projects => fields['excerpt_text'] ?? page.date,
      _Section.now => page.bodyContent.split('\n').first.replaceAll('*', ''),
      _Section.wiki =>
        tags.isEmpty
            ? fields['permalink'] ?? page.fileName ?? ''
            : tags.join(' · '),
      _ => page.date,
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading:
                teaser == null
                    ? Icon(index ? Icons.push_pin_outlined : _section.icon)
                    : ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.network(
                        Uri.parse(config.siteUrl).resolve(teaser).toString(),
                        width: 52,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(_section.icon),
                      ),
                    ),
            title: Text(
              index
                  ? 'Wiki index'
                  : now
                  ? 'Edit Now'
                  : page.title,
            ),
            subtitle: Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _navigateToEditor(page),
            trailing: IconButton(
              tooltip: 'View on gapp.in',
              icon: const Icon(Icons.open_in_new, size: 20),
              onPressed: () => _openPostUrl(page, config),
            ),
          ),
          if (now)
            Padding(
              padding: const EdgeInsets.all(16),
              child: MarkdownBody(
                data: page.bodyContent,
                onTapLink: (_, href, __) {
                  if (href != null) {
                    _launchExternal(
                      Uri.parse(config.siteUrl).resolve(href).toString(),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
