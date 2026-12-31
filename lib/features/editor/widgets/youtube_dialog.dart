import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/youtube.dart';
import '../../../l10n/l10n.dart';

/// Returns a complete Markdown block. The caller owns the original selection.
Future<String?> showYouTubeDialog(
  BuildContext context, {
  YouTubeEmbedMatch? existing,
  String initialUrl = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _YouTubeDialog(existing: existing, initialUrl: initialUrl),
);

enum _Shape { auto, landscape, portrait }

class _YouTubeDialog extends StatefulWidget {
  const _YouTubeDialog({required this.existing, required this.initialUrl});

  final YouTubeEmbedMatch? existing;
  final String initialUrl;

  @override
  State<_YouTubeDialog> createState() => _YouTubeDialogState();
}

class _YouTubeDialogState extends State<_YouTubeDialog> {
  final _url = TextEditingController();
  final _time = TextEditingController();
  final _caption = TextEditingController();
  var _choice = _Shape.auto;
  bool _timeEdited = false;
  YouTubeVideo? _video;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _video = existing?.video ?? parseYouTubeUrl(widget.initialUrl);
    _url.text =
        existing == null
            ? widget.initialUrl
            : 'https://youtu.be/${existing.video.id}';
    if (existing != null) {
      _choice = existing.video.isShort ? _Shape.portrait : _Shape.landscape;
      _caption.text = existing.caption;
    }
    _syncTime();
  }

  @override
  void dispose() {
    _url.dispose();
    _time.dispose();
    _caption.dispose();
    super.dispose();
  }

  void _syncTime() {
    _time.text = youTubeTime(_video?.start ?? 0);
  }

  bool get _portrait => switch (_choice) {
    _Shape.auto => _video?.isShort ?? false,
    _Shape.portrait => true,
    _Shape.landscape => false,
  };

  void _submit() {
    final video = _video;
    final seconds = youTubeSeconds(_time.text);
    if (video == null || seconds == null) return;
    Navigator.pop(
      context,
      youTubeEmbed(
        (
          id: video.id,
          isShort: video.isShort,
          start: seconds == 0 ? null : seconds,
        ),
        portrait: _portrait,
        caption: _caption.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final video = _video;
    final badTime = youTubeSeconds(_time.text) == null;
    final valid = video != null && !badTime;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(12),
      title: Text(
        editing ? 'Edit YouTube video' : context.l10n.addYouTubeTitle,
      ),
      content: SizedBox(
        width: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _url,
              autofocus: _url.text.isEmpty,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Video link',
                hintText: context.l10n.youTubeLinkHint,
                errorText:
                    video == null && _url.text.trim().isNotEmpty
                        ? context.l10n.notAYouTubeLink
                        : null,
              ),
              onChanged:
                  (value) => setState(() {
                    _video = parseYouTubeUrl(value);
                    if (!_timeEdited || _video?.start != null) {
                      _syncTime();
                      _timeEdited = false;
                    }
                  }),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: [
                for (final shape in _Shape.values)
                  ChoiceChip(
                    label: Text(switch (shape) {
                      _Shape.auto => 'Auto',
                      _Shape.landscape => 'Landscape',
                      _Shape.portrait => 'Portrait',
                    }),
                    showCheckmark: false,
                    selected: _choice == shape,
                    onSelected: (_) => setState(() => _choice = shape),
                  ),
              ],
            ),
            if (video != null) ...[
              const SizedBox(height: 8),
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 144,
                    child: AspectRatio(
                      aspectRatio: _portrait ? 9 / 16 : 16 / 9,
                      child: ColoredBox(
                        color: context.colorScheme.surface,
                        child: Image.network(
                          'https://i.ytimg.com/vi/${video.id}/hqdefault.jpg',
                          fit: BoxFit.cover,
                          semanticLabel: 'YouTube thumbnail',
                          errorBuilder:
                              (_, __, ___) => const Icon(Icons.movie_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _portrait ? 'Portrait · 9:16' : 'Landscape · 16:9',
                textAlign: TextAlign.center,
                style: context.textTheme.labelMedium,
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _time,
              keyboardType: TextInputType.datetime,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _timeEdited = true),
              decoration: InputDecoration(
                labelText: 'Start at',
                hintText: '00:00',
                errorText: badTime ? 'Use seconds or a time like 1:30' : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _caption,
              decoration: const InputDecoration(
                labelText: 'Caption (optional)',
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: valid ? _submit : null,
          child: Text(editing ? 'Update' : context.l10n.insertAction),
        ),
      ],
    );
  }
}
