import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../core/api/api_endpoint.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/branding_service.dart';

/// Reads picture and video addresses out of the platform's JSON.
class MediaUrl {
  const MediaUrl._();

  static const _localHosts = {'localhost', '127.0.0.1', '10.0.2.2', '0.0.0.0'};

  /// A full address for [value]: storage paths become site URLs, and links the
  /// server built for its own local address (APP_URL left as localhost) or over
  /// plain http are moved onto the API's origin, which Android will load.
  static String? resolve(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;

    final resolved = BrandingService.resolveUrl(text);
    if (resolved == null) return null;

    final uri = Uri.tryParse(resolved);
    final site = Uri.tryParse(ApiEndpoint.siteOrigin);
    // Signed links (lesson files) must stay exactly as issued.
    if (uri == null ||
        site == null ||
        uri.queryParameters.containsKey('signature')) {
      return resolved;
    }

    final local = _localHosts.contains(uri.host);
    final insecureSameHost =
        uri.scheme == 'http' && site.scheme == 'https' && uri.host == site.host;
    if (local || insecureSameHost) {
      return uri
          .replace(scheme: site.scheme, host: site.host, port: site.port)
          .toString();
    }
    return resolved;
  }

  static String? _first(Map<String, dynamic> item, List<String> keys) {
    for (final key in keys) {
      final url = resolve(item[key]);
      if (url != null) return url;
    }
    return null;
  }

  /// The picture for a piece of content or a course.
  static String? image(Map<String, dynamic> item) =>
      _first(item, [
        'image_url',
        'thumbnail_url',
        'cover_url',
        'banner_url',
        'featured_image',
        'image_path',
        'banner_path',
      ]) ??
      youtubeThumbnail(item['external_url'] ?? item['embed_url']);

  /// A course's picture: its own image when the admin chose one over an
  /// icon, otherwise its banner.
  static String? courseImage(Map<String, dynamic> course) {
    final banner = _first(course, ['banner_url', 'banner_path']);
    if ('${course['visual_type'] ?? ''}' == 'icon') return banner;
    return _first(course, ['image_url', 'image_path']) ?? banner;
  }

  /// An uploaded video file.
  static String? video(Map<String, dynamic> item) =>
      _first(item, ['video_url', 'video_path']);

  /// A YouTube / Vimeo / other page link that plays outside the app.
  static String? externalVideo(Map<String, dynamic> item) {
    final embed = resolve(item['embed_url']);
    if (embed == null) return null;
    return resolve(item['external_url']) ?? embed;
  }

  static String? youtubeThumbnail(dynamic link) {
    final match = RegExp(
      r'(?:youtube(?:-nocookie)?\.com/(?:watch\?(?:.*&)?v=|embed/|shorts/|live/)|youtu\.be/)([\w-]{11})',
    ).firstMatch('${link ?? ''}');
    return match == null
        ? null
        : 'https://i.ytimg.com/vi/${match.group(1)}/hqdefault.jpg';
  }
}

/// A network picture with a loading shimmer and a quiet fallback when it fails.
class YouthNetworkImage extends StatelessWidget {
  const YouthNetworkImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
    this.fallbackIcon = Icons.image_outlined,
    this.semanticLabel,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius borderRadius;
  final IconData fallbackIcon;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final placeholder = Container(
      width: width,
      height: height,
      color: AppColors.primaryLight,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, color: AppColors.primary),
    );

    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        semanticLabel: semanticLabel,
        excludeFromSemantics: semanticLabel == null,
        cacheWidth: width == null || !width!.isFinite
            ? null
            : (width! * dpr).round(),
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : Stack(
                alignment: Alignment.center,
                children: [
                  placeholder,
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ),
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

/// Small square picture for list rows, or [icon] when there is none.
class YouthThumbnail extends StatelessWidget {
  const YouthThumbnail({
    super.key,
    required this.url,
    required this.icon,
    this.size = 48,
    this.iconColor,
    this.background,
  });

  final String? url;
  final IconData icon;
  final double size;
  final Color? iconColor;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * .31);
    if (url != null) {
      return YouthNetworkImage(
        url: url!,
        width: size,
        height: size,
        borderRadius: radius,
        fallbackIcon: icon,
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background ?? AppColors.primaryLight,
        borderRadius: radius,
      ),
      child: Icon(icon, color: iconColor ?? AppColors.primary),
    );
  }
}

/// The picture and/or video of a post: an uploaded video plays here, a YouTube
/// or Vimeo link opens in its app, and a picture opens full screen on tap.
class ContentMediaView extends StatelessWidget {
  const ContentMediaView({super.key, required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final image = MediaUrl.image(item);
    final video = MediaUrl.video(item);
    final external = MediaUrl.externalVideo(item);
    final title = '${item['title'] ?? ''}';

    if (video != null) {
      return YouthVideoPlayer(url: video, posterUrl: image);
    }
    if (external != null) {
      return _PosterButton(
        posterUrl: image,
        icon: Icons.play_circle_fill_rounded,
        label: 'Watch video',
        onTap: () => openExternalUrl(context, external),
      );
    }
    if (image != null) {
      return GestureDetector(
        onTap: () => showFullScreenImage(context, image, title: title),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: YouthNetworkImage(
            url: image,
            borderRadius: BorderRadius.circular(16),
            semanticLabel: title.isEmpty ? null : title,
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _PosterButton extends StatelessWidget {
  const _PosterButton({
    required this.posterUrl,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String? posterUrl;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.black,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (posterUrl != null)
                  Opacity(
                    opacity: .8,
                    child: YouthNetworkImage(url: posterUrl!),
                  ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: Colors.white, size: 62),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plays an uploaded video inside the app. Loads only once the user taps play,
/// so lists and slow connections are not charged for video nobody watches.
class YouthVideoPlayer extends StatefulWidget {
  const YouthVideoPlayer({super.key, required this.url, this.posterUrl});

  final String url;
  final String? posterUrl;

  @override
  State<YouthVideoPlayer> createState() => _YouthVideoPlayerState();
}

class _YouthVideoPlayerState extends State<YouthVideoPlayer> {
  VideoPlayerController? _controller;
  bool _loading = false;
  bool _failed = false;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.addListener(_onTick);
      await controller.play();
      setState(() {
        _controller = controller;
        _loading = false;
      });
    } catch (_) {
      await controller.dispose();
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null) return;
    c.value.isPlaying ? c.pause() : c.play();
  }

  Future<void> _fullScreen() async {
    final c = _controller;
    if (c == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullScreenVideo(controller: c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;

    if (c == null) {
      if (_failed) {
        return _PosterButton(
          posterUrl: widget.posterUrl,
          icon: Icons.open_in_new_rounded,
          label: 'Video could not play here. Tap to open it.',
          onTap: () => openExternalUrl(context, widget.url),
        );
      }
      return Stack(
        alignment: Alignment.center,
        children: [
          _PosterButton(
            posterUrl: widget.posterUrl,
            icon: Icons.play_circle_fill_rounded,
            label: _loading ? 'Loading video…' : 'Play video',
            onTap: _loading ? () {} : _start,
          ),
          if (_loading)
            const Positioned(
              bottom: 16,
              left: 24,
              right: 24,
              child: LinearProgressIndicator(),
            ),
        ],
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: Colors.black,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: _togglePlay,
              child: AspectRatio(
                aspectRatio: c.value.aspectRatio == 0
                    ? 16 / 9
                    : c.value.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(c),
                    if (c.value.isBuffering)
                      const CircularProgressIndicator(color: Colors.white),
                    if (!c.value.isPlaying && !c.value.isBuffering)
                      const Icon(
                        Icons.play_circle_fill_rounded,
                        color: Colors.white70,
                        size: 62,
                      ),
                  ],
                ),
              ),
            ),
            _VideoControls(
              controller: c,
              onTogglePlay: _togglePlay,
              onFullScreen: _fullScreen,
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoControls extends StatelessWidget {
  const _VideoControls({
    required this.controller,
    required this.onTogglePlay,
    this.onFullScreen,
  });

  final VideoPlayerController controller;
  final VoidCallback onTogglePlay;
  final VoidCallback? onFullScreen;

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final v = controller.value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: v.isPlaying ? 'Pause' : 'Play',
            onPressed: onTogglePlay,
            icon: Icon(
              v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
            ),
          ),
          Expanded(
            child: VideoProgressIndicator(
              controller,
              allowScrubbing: true,
              padding: const EdgeInsets.symmetric(vertical: 10),
              colors: VideoProgressColors(
                playedColor: AppColors.primary,
                bufferedColor: Colors.white38,
                backgroundColor: Colors.white12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${_format(v.position)} / ${_format(v.duration)}',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
          if (onFullScreen != null)
            IconButton(
              tooltip: 'Full screen',
              onPressed: onFullScreen,
              icon: const Icon(Icons.fullscreen_rounded, color: Colors.white),
            ),
        ],
      ),
    );
  }
}

class _FullScreenVideo extends StatefulWidget {
  const _FullScreenVideo({required this.controller});
  final VideoPlayerController controller;

  @override
  State<_FullScreenVideo> createState() => _FullScreenVideoState();
}

class _FullScreenVideoState extends State<_FullScreenVideo> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTick);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: GestureDetector(
                  onTap: () => c.value.isPlaying ? c.pause() : c.play(),
                  child: AspectRatio(
                    aspectRatio: c.value.aspectRatio == 0
                        ? 16 / 9
                        : c.value.aspectRatio,
                    child: VideoPlayer(c),
                  ),
                ),
              ),
            ),
            _VideoControls(
              controller: c,
              onTogglePlay: () => c.value.isPlaying ? c.pause() : c.play(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens a picture full screen with pinch to zoom.
Future<void> showFullScreenImage(
  BuildContext context,
  String url, {
  String title = '',
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        body: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Center(
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
                size: 48,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
