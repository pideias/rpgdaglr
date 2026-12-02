import 'package:web/web.dart' as web;

void updateHomeDiceFavicon(int? themeId) {
  final existing = web.document.querySelector('#homedice-theme-favicon');
  if (themeId == null) {
    existing?.remove();
    return;
  }

  final code = themeId.toString().padLeft(2, '0');
  final iconUrl =
      '${web.window.location.origin}/assets/assets/homedice/favicon-$code.png';
  if (existing != null) {
    existing.setAttribute('href', iconUrl);
    return;
  }

  final link = web.document.createElement('link')
    ..id = 'homedice-theme-favicon'
    ..setAttribute('rel', 'icon')
    ..setAttribute('type', 'image/png')
    ..setAttribute('href', iconUrl);
  web.document.head?.appendChild(link);
}
