part of '../main.dart';

class _ProductThumbnail extends StatelessWidget {
  const _ProductThumbnail(
    this.url,
    this.size,
    this.placeholder, {
    this.label,
    super.key,
  });
  final String url;
  final double size;
  final Widget placeholder;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(
      1,
      768,
    );
    return Image.network(
      url,
      width: size,
      height: size,
      cacheWidth: pixels,
      cacheHeight: pixels,
      fit: BoxFit.contain,
      semanticLabel: label,
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
