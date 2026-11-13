import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../config/api_config.dart';

/// A resilient network image widget that automatically attempts
/// multiple candidate URLs (thumbnail, full cover, format alternates, proxy)
/// before falling back to a placeholder widget.
class AppNetworkImage extends StatefulWidget {
  final String imageUrl;
  final String? fallbackUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? placeholder;
  final Widget? errorWidget;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.fallbackUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholder,
    this.errorWidget,
  });

  @override
  State<AppNetworkImage> createState() => _AppNetworkImageState();
}

class _AppNetworkImageState extends State<AppNetworkImage> {
  late List<String> _candidates;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _buildCandidates();
  }

  @override
  void didUpdateWidget(covariant AppNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl || oldWidget.fallbackUrl != widget.fallbackUrl) {
      _currentIndex = 0;
      _buildCandidates();
    }
  }

  void _buildCandidates() {
    final list = <String>[];

    void addUnique(String? u) {
      if (u == null) return;
      final trimmed = u.trim();
      if (trimmed.isNotEmpty && !list.contains(trimmed)) {
        list.add(trimmed);
      }
    }

    addUnique(widget.imageUrl);
    addUnique(widget.fallbackUrl);

    // Generate smart alternatives (e.g. webp <-> jpg/png, thumb_ <-> full)
    final seed = widget.imageUrl.isNotEmpty ? widget.imageUrl : (widget.fallbackUrl ?? '');
    if (seed.isNotEmpty) {
      if (seed.contains('thumb_') && seed.endsWith('.webp')) {
        // Try original jpg
        final withoutThumb = seed.replaceAll('thumb_', '');
        final asJpg = '${withoutThumb.substring(0, withoutThumb.length - 5)}.jpg';
        addUnique(asJpg);
      } else if (seed.contains('img_') && (seed.endsWith('.jpg') || seed.endsWith('.jpeg') || seed.endsWith('.png'))) {
        // Try webp thumb
        final dot = seed.lastIndexOf('.');
        final slash = seed.lastIndexOf('/');
        if (dot > slash) {
          final dir = slash != -1 ? seed.substring(0, slash + 1) : '';
          final fn = slash != -1 ? seed.substring(slash + 1, dot) : seed.substring(0, dot);
          addUnique('${dir}thumb_$fn.webp');
        }
      }

      // If running on Web and image origin is remote deeds.at, add proxy candidates
      if (kIsWeb) {
        final currentUrls = List<String>.from(list);
        for (final u in currentUrls) {
          if (u.contains('deeds.at') && !u.contains('image_proxy')) {
            addUnique(ApiConfig.buildProxyImageUrl(u));
          }
        }
      }
    }

    _candidates = list;
  }

  void _onLoadError() {
    if (_currentIndex + 1 < _candidates.length) {
      if (mounted) {
        setState(() {
          _currentIndex++;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _currentIndex = _candidates.length; // signals all exhausted
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final defaultPlaceholder = widget.placeholder ??
        Container(
          width: widget.width,
          height: widget.height,
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          child: Center(
            child: Icon(
              Icons.image_outlined,
              color: isDark ? const Color(0xFF475569) : const Color(0xFF94A3B8),
              size: 28,
            ),
          ),
        );

    final defaultError = widget.errorWidget ?? defaultPlaceholder;

    if (_candidates.isEmpty || _currentIndex >= _candidates.length) {
      return defaultError;
    }

    final currentUrl = _candidates[_currentIndex];

    return Image.network(
      currentUrl,
      key: ValueKey('app_img_${currentUrl}_$_currentIndex'),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      headers: const {
        'Accept': 'image/webp,image/*,*/*',
      },
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return defaultPlaceholder;
      },
      errorBuilder: (context, error, stackTrace) {
        // Automatically advance to next candidate upon frame build
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _onLoadError();
        });
        return defaultPlaceholder;
      },
    );
  }
}
