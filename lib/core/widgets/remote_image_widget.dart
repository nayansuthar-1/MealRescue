import 'dart:convert';
import 'package:flutter/material.dart';

/// A smart image widget that can display images from:
/// 1. Regular HTTPS URLs (Firebase Storage)
/// 2. Base64 Data URIs (Firestore alternative)
class RemoteImageWidget extends StatelessWidget {
  final String imageUrl;
  final double? height;
  final double? width;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final Widget? placeholder;
  final Widget? errorWidget;
  final bool enableFullScreen;

  const RemoteImageWidget({
    super.key,
    required this.imageUrl,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    this.filterQuality = FilterQuality.medium,
    this.placeholder,
    this.errorWidget,
    this.enableFullScreen = true,
  });

  @override
  Widget build(BuildContext context) {
    Widget image;

    // 1. Check if it's a Base64 Data URI
    if (imageUrl.startsWith('data:image')) {
      try {
        final base64String = imageUrl.split(',').last;
        final bytes = base64Decode(base64String);
        image = Image.memory(
          bytes,
          height: height,
          width: width,
          fit: fit,
          filterQuality: filterQuality,
          errorBuilder: (context, error, stackTrace) =>
              errorWidget ?? _defaultError(),
        );
      } catch (e) {
        image = errorWidget ?? _defaultError();
      }
    } else {
      // 2. Otherwise assume it's a network URL
      image = Image.network(
        imageUrl,
        height: height,
        width: width,
        fit: fit,
        filterQuality: filterQuality,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return placeholder ??
              Center(
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                ),
              );
        },
        errorBuilder: (context, error, stackTrace) =>
            errorWidget ?? _defaultError(),
      );
    }

    if (enableFullScreen) {
      return GestureDetector(
        onTap: () => _showFullScreen(context),
        child: image,
      );
    }
    return image;
  }

  void _showFullScreen(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.white, size: 30),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: InteractiveViewer(
            panEnabled: true,
            minScale: 0.5,
            maxScale: 4.0,
            child: imageUrl.startsWith('data:image')
                ? Image.memory(
                    base64Decode(imageUrl.split(',').last),
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  )
                : Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _defaultError() {
    return Container(
      height: height,
      width: width ?? double.infinity,
      color: Colors.grey.shade200,
      child: const Icon(Icons.broken_image_outlined, color: Colors.grey),
    );
  }
}
