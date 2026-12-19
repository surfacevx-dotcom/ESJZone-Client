import 'package:flutter/material.dart';

import '../services/app_settings.dart';

class NovelCover extends StatelessWidget {
  const NovelCover({
    super.key,
    required this.coverUrl,
    required this.title,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = 8.0,
  });

  final String coverUrl;
  final String title;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double borderRadius;

  static bool isValidCoverUrl(String? url) {
    if (url == null) return false;
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.contains('empty.jpg') ||
        trimmed.contains('nophoto') ||
        trimmed.contains('discord') ||
        trimmed.contains('/uploads/avatar/') ||
        trimmed.contains('kookapp') ||
        trimmed.contains('assets/img/logo') ||
        trimmed.contains('favicon')) {
      return false;
    }
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  Widget _buildPlaceholder(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final shortTitle = title.trim().isNotEmpty
        ? (title.trim().length > 8 ? title.trim().substring(0, 8) : title.trim())
        : '小說';

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.grey[200],
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF2C2C34), const Color(0xFF1E1E24)]
              : [const Color(0xFFE8EAF0), const Color(0xFFD4D8E2)],
        ),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black12,
          width: 0.5,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxH = constraints.maxHeight;
          final isSmall = maxH > 0 && maxH < 95;

          return Center(
            child: Padding(
              padding: const EdgeInsets.all(4.0),
              child: isSmall
                  ? Icon(
                      Icons.auto_stories_rounded,
                      size: (maxH * 0.4).clamp(16.0, 24.0),
                      color: theme.colorScheme.primary.withAlpha(180),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.auto_stories_rounded,
                            size: 28,
                            color: theme.colorScheme.primary.withAlpha(180),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            shortTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.dataSaverNotifier,
      builder: (context, dataSaver, _) {
        if (dataSaver || !isValidCoverUrl(coverUrl)) {
          return _buildPlaceholder(context);
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Image.network(
            coverUrl,
            width: width,
            height: height,
            fit: fit,
            headers: const {
              'Referer': 'https://www.esjzone.cc/',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            },
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                width: width,
                height: height,
                color: Colors.grey.withAlpha(50),
                child: const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) =>
                _buildPlaceholder(context),
          ),
        );
      },
    );
  }
}
