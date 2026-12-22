// Video link parsing (F2.1) and public metadata lookup.
//
// Recipe Genie never downloads or re-hosts a creator's video (§2.5, NF5).
// It reads only what each platform publishes for link previews: oEmbed for
// YouTube and TikTok, Open Graph tags for Instagram.

import 'dart:convert';
import 'dart:io' hide BytesBuilder;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import '../models/models.dart';

class VideoLink {
  const VideoLink({required this.url, required this.platform, this.creator, this.youtubeId});
  final Uri url;
  final SourcePlatform platform;
  final String? creator;
  final String? youtubeId;

  /// The URL Gemini should watch (YouTube) or read (others).
  String get canonical => youtubeId != null ? 'https://www.youtube.com/watch?v=$youtubeId' : url.toString();
}

class VideoMeta {
  const VideoMeta({
    required this.link,
    this.creator,
    this.caption,
    this.thumbnailUrl,
    this.thumbnailBytes,
  });

  final VideoLink link;
  final String? creator;
  final String? caption;
  final String? thumbnailUrl;
  final Uint8List? thumbnailBytes;
}

abstract final class LinkParser {
  static final _urlPattern = RegExp(
    r'https?://[^\s]+|(?:www\.|m\.|vm\.|vt\.)?(?:tiktok|instagram|youtube|youtu)\.[a-z.]+/[^\s]*',
    caseSensitive: false,
  );

  /// Pulls the first URL out of free text (people often paste "Check this out https://…").
  static String? extractUrl(String text) => _urlPattern.firstMatch(text.trim())?.group(0);

  static bool looksLikeLink(String text) => extractUrl(text) != null;

  /// Parses Instagram, TikTok and YouTube links. Returns null for anything else.
  static VideoLink? parse(String text) {
    var raw = extractUrl(text);
    if (raw == null) return null;
    if (!raw.startsWith('http')) raw = 'https://$raw';
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) return null;

    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^(www|m)\.'), '');
    if (host.endsWith('tiktok.com')) {
      String? creator;
      for (final seg in uri.pathSegments) {
        if (seg.startsWith('@') && seg.length > 1) creator = seg;
      }
      return VideoLink(url: uri, platform: SourcePlatform.tiktok, creator: creator);
    }
    if (host.endsWith('instagram.com')) {
      final ok = uri.pathSegments.isNotEmpty && const {'reel', 'reels', 'p', 'tv'}.contains(uri.pathSegments.first);
      return ok ? VideoLink(url: uri, platform: SourcePlatform.instagram) : null;
    }
    if (host.endsWith('youtube.com') || host == 'youtu.be') {
      final id = youtubeId(uri);
      return id == null ? null : VideoLink(url: uri, platform: SourcePlatform.youtube, youtubeId: id);
    }
    return null;
  }

  static String? youtubeId(Uri uri) {
    final host = uri.host.toLowerCase();
    String? id;
    if (host.contains('youtu.be')) {
      id = uri.pathSegments.firstOrNull;
    } else if (uri.queryParameters['v'] != null) {
      id = uri.queryParameters['v'];
    } else if (uri.pathSegments.length >= 2 && const {'shorts', 'embed', 'live', 'v'}.contains(uri.pathSegments.first)) {
      id = uri.pathSegments[1];
    }
    if (id == null || !RegExp(r'^[A-Za-z0-9_-]{6,20}$').hasMatch(id)) return null;
    return id;
  }
}

class LinkResolver {
  LinkResolver({HttpClient? client}) : _client = client ?? (HttpClient()..connectionTimeout = const Duration(seconds: 8));

  final HttpClient _client;

  static const _ua =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

  /// Looks up the public preview data for a link. Never throws: missing
  /// metadata just means Gemini gets less context.
  Future<VideoMeta> resolve(VideoLink link) async {
    try {
      switch (link.platform) {
        case SourcePlatform.youtube:
          final j = await _json(Uri.https('www.youtube.com', '/oembed', {'url': link.canonical, 'format': 'json'}));
          return VideoMeta(
            link: link,
            creator: j?['author_name'] as String?,
            caption: j?['title'] as String?,
            thumbnailUrl: 'https://i.ytimg.com/vi/${link.youtubeId}/hqdefault.jpg',
          );
        case SourcePlatform.tiktok:
          var target = link.url;
          if (target.host.startsWith('vm.') || target.host.startsWith('vt.')) {
            target = await _finalUrl(target) ?? target;
          }
          final j = await _json(Uri.https('www.tiktok.com', '/oembed', {'url': target.toString()}));
          final handle = j?['author_unique_id'] as String?;
          final thumb = j?['thumbnail_url'] as String?;
          return VideoMeta(
            link: VideoLink(url: target, platform: link.platform, creator: link.creator),
            creator: handle != null ? '@$handle' : (link.creator ?? j?['author_name'] as String?),
            caption: j?['title'] as String?,
            thumbnailUrl: thumb,
            thumbnailBytes: thumb != null ? await _bytes(Uri.parse(thumb)) : null,
          );
        case SourcePlatform.instagram:
          final html = await _text(link.url);
          final og = html == null ? const <String, String>{} : _openGraph(html);
          final title = og['og:title'];
          final thumb = og['og:image'];
          return VideoMeta(
            link: link,
            creator: _instagramCreator(title, link.url),
            caption: og['og:description'] ?? title,
            thumbnailUrl: thumb,
            thumbnailBytes: thumb != null ? await _bytes(Uri.parse(thumb)) : null,
          );
      }
    } catch (e) {
      debugPrint('Link metadata lookup failed: $e');
      return VideoMeta(link: link, creator: link.creator);
    }
  }

  Future<Uri?> _finalUrl(Uri u) async {
    final req = await _client.getUrl(u);
    req.headers.set(HttpHeaders.userAgentHeader, _ua);
    final res = await req.close().timeout(const Duration(seconds: 8));
    await res.drain<void>();
    return res.redirects.isNotEmpty ? res.redirects.last.location.resolveUri(u) : u;
  }

  Future<Map<String, dynamic>?> _json(Uri u) async {
    final t = await _text(u);
    if (t == null) return null;
    final d = jsonDecode(t);
    return d is Map<String, dynamic> ? d : null;
  }

  Future<String?> _text(Uri u) async {
    final req = await _client.getUrl(u);
    req.headers.set(HttpHeaders.userAgentHeader, _ua);
    req.headers.set(HttpHeaders.acceptLanguageHeader, 'en-GB,en;q=0.9');
    final res = await req.close().timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      await res.drain<void>();
      return null;
    }
    return res.transform(utf8.decoder).join();
  }

  Future<Uint8List?> _bytes(Uri u) async {
    try {
      final req = await _client.getUrl(u);
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final b = BytesBuilder(copy: false);
      await for (final chunk in res) {
        b.add(chunk);
        if (b.length > 4 * 1024 * 1024) return null;
      }
      return b.takeBytes();
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> _openGraph(String html) {
    final out = <String, String>{};
    final meta = RegExp(r'<meta\s+[^>]*>', caseSensitive: false);
    final prop = RegExp(r'''(?:property|name)\s*=\s*["']([^"']+)["']''', caseSensitive: false);
    final content = RegExp(r'''content\s*=\s*["']([^"']*)["']''', caseSensitive: false);
    for (final m in meta.allMatches(html)) {
      final tag = m.group(0)!;
      final p = prop.firstMatch(tag)?.group(1);
      final c = content.firstMatch(tag)?.group(1);
      if (p != null && c != null && p.startsWith('og:')) out[p] = _unescape(c);
    }
    return out;
  }

  static String? _instagramCreator(String? ogTitle, Uri url) {
    if (ogTitle == null) return null;
    final m = RegExp(r'^(.+?) on Instagram').firstMatch(ogTitle);
    return m?.group(1)?.trim();
  }

  static String _unescape(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&#x27;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
}
