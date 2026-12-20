enum DownloadKind {
  single,
  playlist,
  autoMix,
}

class ClassifiedUrl {
  final String platform;
  final DownloadKind kind;
  final String normalizedUrl;
  final String? videoId;
  final String? playlistId;

  const ClassifiedUrl({
    required this.platform,
    required this.kind,
    required this.normalizedUrl,
    this.videoId,
    this.playlistId,
  });

  @override
  String toString() {
    return 'ClassifiedUrl('
        'platform: $platform, '
        'kind: $kind, '
        'url: $normalizedUrl)';
  }
}

const supportedPlatforms = {
  'youtube',
  'instagram',
  'twitter',
  'facebook',
  'tiktok',
  'reddit',
  'soundcloud',
  'bandcamp',
  'twitch',
  'vimeo',
  'web',
};

bool _matchesHost(String host, String domain) {
  return host == domain || host.endsWith('.$domain');
}

String _detectPlatform(String host) {
  if (_matchesHost(host, 'youtube.com') ||
      _matchesHost(host, 'youtu.be')) {
    return 'youtube';
  }

  if (_matchesHost(host, 'instagram.com') ||
      _matchesHost(host, 'instagr.am')) {
    return 'instagram';
  }

  if (_matchesHost(host, 'x.com') ||
      _matchesHost(host, 'twitter.com')) {
    return 'twitter';
  }

  if (_matchesHost(host, 'facebook.com') ||
      _matchesHost(host, 'fb.watch') ||
      _matchesHost(host, 'fb.com')) {
    return 'facebook';
  }

  if (_matchesHost(host, 'tiktok.com')) return 'tiktok';
  if (_matchesHost(host, 'reddit.com') ||
      _matchesHost(host, 'redd.it')) {
    return 'reddit';
  }

  if (_matchesHost(host, 'soundcloud.com')) return 'soundcloud';
  if (_matchesHost(host, 'bandcamp.com')) return 'bandcamp';
  if (_matchesHost(host, 'twitch.tv')) return 'twitch';
  if (_matchesHost(host, 'vimeo.com')) return 'vimeo';

  return 'web';
}

ClassifiedUrl classifyUrl(
  String rawUrl, {
  String forcedPlatform = 'auto',
}) {
  var input = rawUrl.trim();

  if (input.isEmpty) {
    throw const FormatException('URL cannot be empty.');
  }

  final hasExplicitScheme = RegExp(
    r'^[a-zA-Z][a-zA-Z0-9+.-]*://',
  ).hasMatch(input);

  if (!hasExplicitScheme) {
    input = 'https://$input';
  }

  final uri = Uri.tryParse(input);

  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      !{'http', 'https'}.contains(uri.scheme.toLowerCase())) {
    throw const FormatException('Invalid HTTP or HTTPS URL.');
  }

  final host = uri.host.toLowerCase();

  if (forcedPlatform != 'auto' &&
      !supportedPlatforms.contains(forcedPlatform)) {
    throw ArgumentError.value(
      forcedPlatform,
      'forcedPlatform',
      'Unsupported platform selection.',
    );
  }

  final platform = forcedPlatform == 'auto'
      ? _detectPlatform(host)
      : forcedPlatform;

  var kind = DownloadKind.single;
  String? videoId;
  String? playlistId;
  var normalizedUrl = uri.toString();

  if (platform == 'youtube') {
    videoId = uri.queryParameters['v'];
    playlistId = uri.queryParameters['list'];

    if (videoId == null && _matchesHost(host, 'youtu.be')) {
      final parts = uri.pathSegments;
      if (parts.isNotEmpty) {
        videoId = parts.first;
      }
    }

    if (playlistId != null && playlistId.startsWith('RD')) {
      kind = DownloadKind.autoMix;

      final seed = videoId != null && videoId.length == 11
          ? videoId
          : playlistId.length >= 13
              ? playlistId.substring(2, 13)
              : null;

      if (seed != null && seed.length == 11) {
        normalizedUrl = Uri.https(
          'www.youtube.com',
          '/watch',
          {
            'v': seed,
            'list': playlistId,
          },
        ).toString();

        videoId = seed;
      }
    } else if (playlistId != null && playlistId.isNotEmpty) {
      kind = DownloadKind.playlist;
    }
  }

  if (platform == 'soundcloud' &&
      uri.path.toLowerCase().contains('/sets/')) {
    kind = DownloadKind.playlist;
  }

  if (platform == 'bandcamp' &&
      uri.path.toLowerCase().contains('/album/')) {
    kind = DownloadKind.playlist;
  }

  return ClassifiedUrl(
    platform: platform,
    kind: kind,
    normalizedUrl: normalizedUrl,
    videoId: videoId,
    playlistId: playlistId,
  );
}
