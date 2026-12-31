import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'site_index.dart';

/// Adaptive shell shared by the published-page and album pickers.
class IndexDialog<T> extends StatefulWidget {
  const IndexDialog({
    required this.title,
    required this.index,
    required this.builder,
    this.canRefresh = true,
    this.onBack,
    super.key,
  });

  final String title;
  final PublicIndex<T> index;
  final Widget Function(List<T> items) builder;
  final VoidCallback? onBack;
  final bool canRefresh;

  @override
  State<IndexDialog<T>> createState() => _IndexDialogState<T>();
}

class _IndexDialogState<T> extends State<IndexDialog<T>> {
  late Future<List<T>> _load = widget.index.load();

  void _refresh() {
    setState(() {
      _load = widget.index.load(refresh: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final contents = PopScope(
      canPop: widget.onBack == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.onBack?.call();
      },
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: Row(
                children: [
                  if (widget.onBack != null)
                    BackButton(onPressed: widget.onBack)
                  else
                    const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleLarge,
                    ),
                  ),
                  if (widget.canRefresh)
                    IconButton(
                      tooltip: 'Refresh from gapp.in',
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  CloseButton(onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<T>>(
                future: _load,
                builder: (context, snapshot) {
                  if (snapshot.hasData) return widget.builder(snapshot.data!);
                  if (!snapshot.hasError) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Text(
                            'Couldn’t load the published index from gapp.in.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.refresh_rounded),
                            onPressed: _refresh,
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (size.width < 600 || size.height < 500) {
      return Dialog.fullscreen(child: contents);
    }
    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(24),
      child: SizedBox(width: 720, height: 680, child: contents),
    );
  }
}
