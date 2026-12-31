part of 'editor_screen.dart';

class _PageDetails extends ConsumerStatefulWidget {
  const _PageDetails({
    required this.values,
    required this.directory,
    required this.title,
    required this.path,
  });
  final Map<String, String> values;
  final String directory;
  final String title;
  final String path;
  @override
  ConsumerState<_PageDetails> createState() => _PageDetailsState();
}

class _PageDetailsState extends ConsumerState<_PageDetails> {
  final _form = GlobalKey<FormState>();
  bool get project => widget.directory == '_projects';
  bool get wiki => widget.directory == '_wiki';
  String get imageKey => project ? 'teaser' : 'image';
  late final fields = <String, TextEditingController>{
    for (final key in [
      if (project) ...projectFields,
      if (project || wiki) 'permalink',
      if (!wiki && !project) 'image',
    ])
      key: TextEditingController(text: widget.values[key]),
  };
  late final EditorState initial = ref.read(editorControllerProvider);
  late List<String> tags = initial.tags;
  DateTime? date;

  @override
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage(bool album) async {
    String? url;
    if (album) {
      url = await showAlbumPicker(context, singlePhoto: true);
    } else {
      final manager = ref.read(imageManagerProvider.notifier);
      final name = await manager.pickImage();
      if (name != null) {
        final markdown = manager.generateMarkdownImage(name);
        url = markdown.substring(
          markdown.indexOf('](') + 2,
          markdown.length - 1,
        );
      }
    }
    if (mounted && url != null) setState(() => fields[imageKey]!.text = url!);
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate:
          date ?? initial.publishDate ?? initial.originalDate ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2150),
    );
    if (mounted && selected != null) setState(() => date = selected);
  }

  Widget _input(String key, String label, {String? hint}) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextFormField(
      controller: fields[key],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
      ),
      keyboardType:
          key == 'excerpt_text' ? TextInputType.text : TextInputType.url,
      autocorrect: key == 'excerpt_text',
      onChanged: (_) => setState(() {}),
      validator: (text) {
        final value = text?.trim() ?? '';
        if (value.isEmpty || key == 'excerpt_text') return null;
        final uri = Uri.tryParse(value);
        final local =
            uri != null &&
            !uri.hasAuthority &&
            value.startsWith('/') &&
            !value.contains(RegExp(r'[\s\\]'));
        if (key == 'permalink') {
          if (!local ||
              !value.startsWith('/${widget.directory.substring(1)}/') ||
              uri.hasQuery ||
              uri.hasFragment) {
            return 'Use /${widget.directory.substring(1)}/page-name/';
          }
        } else if (!local &&
            (uri == null ||
                !['https', 'http'].contains(uri.scheme) ||
                uri.host.isEmpty)) {
          return 'Use a web address or a path starting with /';
        }
        return null;
      },
    ),
  );

  void _save() {
    if (!_form.currentState!.validate()) return;
    final controller = ref.read(editorControllerProvider.notifier);
    if (date != null) controller.updatePublishDate(date!);
    if (wiki && tags != initial.tags) controller.updateTags(tags);
    final values = {for (final e in fields.entries) e.key: e.value.text.trim()};
    // A blank collection URL keeps the existing permalink or auto-generates
    // one for a new page after filename collisions are resolved.
    if (values['permalink'] == '') values.remove('permalink');
    Navigator.pop(context, values);
  }

  @override
  Widget build(BuildContext context) {
    final image = fields[imageKey]?.text.trim() ?? '';
    final imageUri = Uri.tryParse(
      'https://www.gapp.in',
    )?.resolveUri(Uri.tryParse(image) ?? Uri());
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Text(
        project
            ? 'Project card and links'
            : wiki
            ? 'Wiki page'
            : 'Featured image',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!wiki) ...[
                  if (image.isNotEmpty &&
                      imageUri != null &&
                      ['http', 'https'].contains(imageUri.scheme))
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        imageUri.toString(),
                        width: double.infinity,
                        height: 146,
                        fit: BoxFit.cover,
                        errorBuilder:
                            (_, __, ___) =>
                                const Text('Image preview unavailable'),
                      ),
                    ),
                  if (project) ...[
                    const SizedBox(height: 10),
                    Text(
                      widget.title.isEmpty ? 'New project' : widget.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(fields['excerpt_text']!.text),
                    _input('excerpt_text', 'Short description'),
                  ],
                  _input(imageKey, project ? 'Teaser image' : 'Image URL'),
                  Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: () => _pickImage(true),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Glickr'),
                      ),
                      TextButton.icon(
                        onPressed: () => _pickImage(false),
                        icon: const Icon(Icons.upload),
                        label: const Text('Upload'),
                      ),
                      if (image.isNotEmpty)
                        TextButton(
                          onPressed:
                              () => setState(() => fields[imageKey]!.clear()),
                          child: const Text('Remove'),
                        ),
                    ],
                  ),
                ],
                if (project) ...[
                  _input('project_url', 'Project website'),
                  _input('source_url', 'Source code'),
                  _input('download_url', 'Download'),
                ],
                if (wiki)
                  _ChipEditor(
                    label: 'Tags',
                    hint: 'Add a tag',
                    values: tags,
                    onChanged: (next) => setState(() => tags = next),
                  ),
                if (project || wiki) ...[
                  _input(
                    'permalink',
                    'Permalink',
                    hint:
                        collectionUrl(widget.path) ??
                        'Generated from the title',
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_outlined),
                    title: Text(
                      DateFormat.yMMMd().format(
                        date ??
                            initial.publishDate ??
                            initial.originalDate ??
                            DateTime.now(),
                      ),
                    ),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: _pickDate,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Done')),
      ],
    );
  }
}
