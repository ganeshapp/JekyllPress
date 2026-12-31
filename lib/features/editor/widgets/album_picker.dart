import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/external_url.dart';
import 'index_dialog.dart';
import 'site_index.dart';

export 'site_index.dart' show SiteAlbum, AlbumPhoto, albumIndex;

/// Reuse the original Glickr URLs. The picker never stages files for upload.
Future<String?> showAlbumPicker(
  BuildContext context, {
  bool insert = true,
  bool singlePhoto = false,
  PublicIndex<SiteAlbum>? index,
}) => showDialog<String>(
  context: context,
  useSafeArea: false,
  builder:
      (_) => _AlbumPicker(
        insert: insert,
        singlePhoto: singlePhoto,
        index: index ?? albumIndex,
      ),
);

class _AlbumPicker extends StatefulWidget {
  const _AlbumPicker({
    required this.insert,
    required this.singlePhoto,
    required this.index,
  });
  final bool singlePhoto;
  final bool insert;
  final PublicIndex<SiteAlbum> index;

  @override
  State<_AlbumPicker> createState() => _AlbumPickerState();
}

class _AlbumPickerState extends State<_AlbumPicker> {
  SiteAlbum? _album;
  final _picked = <AlbumPhoto>[];

  void _back() {
    setState(() {
      _album = null;
      _picked.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final album = _album;
    return IndexDialog<SiteAlbum>(
      title:
          album?.title ??
          (widget.singlePhoto
              ? 'Choose a photo'
              : widget.insert
              ? 'Insert from Glickr'
              : 'Albums'),
      index: widget.index,
      onBack: album == null ? null : _back,
      canRefresh: album == null,
      builder: (albums) {
        if (album != null) return _gallery(album);
        if (albums.isEmpty) {
          return const Center(child: Text('No published albums yet.'));
        }
        return ListView.builder(
          itemCount: albums.length,
          itemBuilder: (context, index) {
            final item = albums[index];
            final count = item.images.length;
            return ListTile(
              onTap: () => setState(() => _album = item),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 10,
              ),
              leading: SizedBox.square(
                dimension: 56,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child:
                      item.cover == null
                          ? const Icon(Icons.video_library_outlined)
                          : _thumbnail(item.cover!),
                ),
              ),
              title: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                [
                  count == 1 ? '1 photo' : '$count photos',
                  if (item.summary.isNotEmpty) item.summary,
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            );
          },
        );
      },
    );
  }

  Widget _gallery(SiteAlbum album) {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              if (widget.insert && !widget.singlePhoto) ...[
                TextButton.icon(
                  icon: const Icon(Icons.link_rounded),
                  label: const Text('Album link'),
                  onPressed: () => Navigator.pop(context, album.markdown),
                ),
                if (album.cover != null)
                  TextButton.icon(
                    icon: const Icon(Icons.photo_outlined),
                    label: const Text('Cover + title'),
                    onPressed:
                        () => Navigator.pop(context, album.coverMarkdown),
                  ),
              ],
              if (widget.insert && !widget.singlePhoto)
                IconButton(
                  tooltip: 'View album on gapp.in',
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: () => openExternalUrl(context, album.publicUrl),
                )
              else
                TextButton.icon(
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: () => openExternalUrl(context, album.publicUrl),
                  label: const Text('View album on gapp.in'),
                ),
            ],
          ),
        ),
        Expanded(
          child:
              album.images.isEmpty
                  ? const Center(child: Text('This album has no still photos.'))
                  : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 178,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                        ),
                    itemCount: album.images.length,
                    itemBuilder: (context, index) => _tile(album.images[index]),
                  ),
        ),
        if (widget.insert && !widget.singlePhoto && album.images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _picked.isEmpty
                        ? 'Select photos'
                        : '${_picked.length} selected',
                    style: context.textTheme.labelLarge,
                  ),
                ),
                FilledButton(
                  onPressed:
                      _picked.isEmpty
                          ? null
                          : () => Navigator.pop(
                            context,
                            _picked.map((photo) => photo.markdown).join('\n\n'),
                          ),
                  child: const Text('Insert'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _tile(AlbumPhoto photo) {
    final order = _picked.indexOf(photo) + 1;
    final label =
        photo.caption.isEmpty ? photo.url.split('/').last : photo.caption;
    return Semantics(
      selected: order > 0,
      button: true,
      child: Tooltip(
        message: label,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _thumbnail(photo.url),
              if (order > 0) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: context.colorScheme.primary,
                      width: 3,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: context.colorScheme.primary,
                    foregroundColor: context.colorScheme.onPrimary,
                    child: Text('$order'),
                  ),
                ),
              ],
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    if (widget.singlePhoto) {
                      Navigator.pop(context, photo.url);
                      return;
                    }
                    if (!widget.insert) {
                      openExternalUrl(context, photo.publicUrl);
                      return;
                    }
                    setState(() {
                      if (order > 0) {
                        _picked.remove(photo);
                      } else {
                        _picked.add(photo);
                      }
                    });
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumbnail(String path) => ColoredBox(
    color: context.colorScheme.surfaceContainerHighest,
    child: Image.network(
      '$siteOrigin$path',
      excludeFromSemantics: true,
      cacheWidth: 360,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined),
    ),
  );
}
