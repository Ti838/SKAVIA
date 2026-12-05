import 'package:flutter/material.dart';

import '../../core/storage/remote_storage_datasource.dart';

/// Displays an image stored either as an `https://` URL or a private
/// Supabase Storage `bucket/objectPath` reference via short-lived signed URLs.
class StorageNetworkImage extends StatefulWidget {
  final String source;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget Function(BuildContext context)? errorBuilder;
  final Widget Function(BuildContext context)? placeholderBuilder;

  const StorageNetworkImage({
    super.key,
    required this.source,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.errorBuilder,
    this.placeholderBuilder,
  });

  @override
  State<StorageNetworkImage> createState() => _StorageNetworkImageState();
}

class _StorageNetworkImageState extends State<StorageNetworkImage> {
  String? _resolvedUrl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant StorageNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final raw = widget.source.trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      if (mounted) {
        setState(() {
          _resolvedUrl = raw;
          _loading = false;
        });
      }
      return;
    }

    setState(() {
      _resolvedUrl = null;
      _loading = true;
    });

    final url = await RemoteStorageDataSource.resolveDisplayUrl(raw);
    if (!mounted) return;
    setState(() {
      _resolvedUrl = url;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return widget.placeholderBuilder?.call(context) ??
          const SizedBox.shrink();
    }
    final url = _resolvedUrl;
    if (url == null || url.isEmpty) {
      return widget.errorBuilder?.call(context) ?? const SizedBox.shrink();
    }

    return Image.network(
      url,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      errorBuilder: (ctx, _, _) =>
          widget.errorBuilder?.call(ctx) ?? const SizedBox.shrink(),
      loadingBuilder: widget.placeholderBuilder != null
          ? (ctx, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return widget.placeholderBuilder!(ctx);
            }
          : null,
    );
  }
}
