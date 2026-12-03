// Downloads the system logo and app icon set in Admin > Settings on the platform,
// writes them into assets/branding/, and regenerates the Android and iOS launcher
// icons from them.
//
// Launcher icons are compiled into the app, so run this before every store build
// (and after the logo or favicon changes):
//
//   dart run tool/sync_brand_assets.dart
//   dart run tool/sync_brand_assets.dart --api https://example.org/api/v1
//   dart run tool/sync_brand_assets.dart --no-launcher-icons   # images only
//
// The platform picks the icon image: the favicon when it is an SVG or a PNG/WebP of
// at least 192 px, otherwise the logo. SVG uploads cannot be converted here; upload
// a PNG favicon or logo to use them.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

const defaultApi = 'https://couyp.kemmytech.com/api/v1';
const outDir = 'assets/branding';
const iconSize = 1024;

Future<void> main(List<String> args) async {
  final api =
      _option(args, '--api') ??
      Platform.environment['API_BASE_URL'] ??
      defaultApi;
  final runLauncher = !args.contains('--no-launcher-icons');

  stdout.writeln('Reading branding from $api/branding');
  final brand = await _branding(api);
  stdout.writeln('System name: ${brand['name']} (${brand['short_name']})');

  final logoUrl = _url(brand['logo_url']);
  final iconUrl = _url(brand['app_icon_url']) ?? logoUrl;

  if (logoUrl == null && iconUrl == null) {
    _fail(
      'No logo or favicon is uploaded. Add one in Admin > Settings > Appearance.',
    );
  }

  final logo = logoUrl == null ? null : await _download(logoUrl, 'logo');
  final icon = iconUrl == null ? logo : await _download(iconUrl, 'app icon');
  if (icon == null) _fail('The app icon could not be read.');

  if (icon.width < 512 || icon.height < 512) {
    stderr.writeln(
      'Warning: the icon image is ${icon.width}x${icon.height}. '
      'Upload a favicon or logo of at least 1024x1024 for sharp app icons.',
    );
  }

  // iOS and older Android: icon on a white square, nearly full size.
  _write(
    'app_icon.png',
    _square(icon, fill: 0.86, background: img.ColorRgb8(255, 255, 255)),
  );
  // Android adaptive icon foreground: transparent, inside the 66% safe zone.
  _write('app_icon_foreground.png', _square(icon, fill: 0.64));
  // In-app images used on the start screen before the network answers.
  _write('logo_mark.png', _square(icon, fill: 1));
  final mark = logo ?? icon;
  _write('logo.png', _square(mark, fill: 1));
  _write('splash_logo.png', _square(mark, fill: 1));

  if (!runLauncher) {
    stdout.writeln('Skipped launcher icons (--no-launcher-icons).');
    return;
  }

  stdout.writeln('Generating Android and iOS launcher icons…');
  final result = await Process.run(Platform.isWindows ? 'dart.bat' : 'dart', [
    'run',
    'flutter_launcher_icons',
  ], runInShell: true);
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  if (result.exitCode != 0) _fail('flutter_launcher_icons failed.');
  _undoXcodeSettingBug();
  stdout.writeln('Done. Rebuild the app to see the new icon.');
}

/// flutter_launcher_icons rewrites an unrelated Xcode setting
/// (ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = YES -> AppIcon),
/// which breaks iOS builds. Put it back.
void _undoXcodeSettingBug() {
  final project = File('ios/Runner.xcodeproj/project.pbxproj');
  if (!project.existsSync()) return;
  const setting =
      'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS';
  final text = project.readAsStringSync();
  final fixed = text.replaceAll('$setting = AppIcon;', '$setting = YES;');
  if (fixed != text) project.writeAsStringSync(fixed);
}

Future<Map<String, dynamic>> _branding(String api) async {
  final base = api.endsWith('/') ? api.substring(0, api.length - 1) : api;
  final response = await http.get(
    Uri.parse('$base/branding'),
    headers: const {'Accept': 'application/json'},
  );
  if (response.statusCode != 200) {
    _fail('GET $base/branding answered ${response.statusCode}.');
  }
  final body = jsonDecode(response.body);
  if (body is! Map || body['data'] is! Map) {
    _fail('Unexpected /branding response.');
  }
  return Map<String, dynamic>.from(body['data'] as Map);
}

Future<img.Image> _download(String url, String what) async {
  stdout.writeln('Downloading $what: $url');
  final response = await http.get(Uri.parse(url));
  if (response.statusCode != 200) _fail('Could not download the $what ($url).');

  final type = response.headers['content-type'] ?? '';
  if (type.contains('svg')) {
    _fail(
      'The $what is an SVG, which cannot be turned into app icons here. '
      'Upload a PNG version in Admin > Settings > Appearance.',
    );
  }
  final decoded = img.decodeImage(Uint8List.fromList(response.bodyBytes));
  if (decoded == null) {
    _fail('The $what is not an image this tool can read ($type).');
  }
  return _trimBorder(decoded);
}

/// Removes a plain margin (transparent, or the colour of the corner pixel) so the
/// artwork, not its padding, fills the icon.
img.Image _trimBorder(img.Image source) {
  var trimmed = img.trim(source, mode: img.TrimMode.transparent);
  trimmed = img.trim(trimmed, mode: img.TrimMode.topLeftColor);
  // Keep the original if trimming would leave almost nothing.
  return trimmed.width < 16 || trimmed.height < 16 ? source : trimmed;
}

/// [source] scaled to fit [fill] of a [iconSize] square, centred.
img.Image _square(
  img.Image source, {
  required double fill,
  img.Color? background,
}) {
  final canvas = img.Image(width: iconSize, height: iconSize, numChannels: 4);
  img.fill(canvas, color: background ?? img.ColorRgba8(0, 0, 0, 0));

  final box = (iconSize * fill).round();
  final scale =
      box / (source.width > source.height ? source.width : source.height);
  final resized = img.copyResize(
    source,
    width: (source.width * scale).round(),
    height: (source.height * scale).round(),
    interpolation: img.Interpolation.cubic,
  );
  img.compositeImage(
    canvas,
    resized,
    dstX: (iconSize - resized.width) ~/ 2,
    dstY: (iconSize - resized.height) ~/ 2,
  );
  return canvas;
}

void _write(String name, img.Image image) {
  File('$outDir/$name').writeAsBytesSync(img.encodePng(image));
  stdout.writeln('Wrote $outDir/$name');
}

String? _url(dynamic value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? null : text;
}

String? _option(List<String> args, String name) {
  final index = args.indexOf(name);
  return index >= 0 && index + 1 < args.length ? args[index + 1] : null;
}

Never _fail(String message) {
  stderr.writeln('Error: $message');
  exit(1);
}
