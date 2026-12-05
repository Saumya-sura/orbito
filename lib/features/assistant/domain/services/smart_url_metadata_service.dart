class UrlMetadataResult {
  final String rawUrl;
  final String cleanTitle;
  final int estimatedReadingMinutes;
  final String readingTimeLabel; // e.g. "7-min read"
  final List<String> derivedTags;
  final String domain;

  const UrlMetadataResult({
    required this.rawUrl,
    required this.cleanTitle,
    required this.estimatedReadingMinutes,
    required this.readingTimeLabel,
    required this.derivedTags,
    required this.domain,
  });
}

class SmartUrlMetadataService {
  /// Extracts clean readable title, estimated read time, and tags from URL
  static UrlMetadataResult analyzeUrl(String url) {
    var cleanUrl = url.trim();
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      cleanUrl = 'https://$cleanUrl';
    }

    Uri uri;
    try {
      uri = Uri.parse(cleanUrl);
    } catch (_) {
      return UrlMetadataResult(
        rawUrl: url,
        cleanTitle: 'Web Resource',
        estimatedReadingMinutes: 5,
        readingTimeLabel: '5-min read',
        derivedTags: const ['reading_list'],
        domain: 'web',
      );
    }

    final domain = uri.host.replaceFirst(RegExp(r'^www\.'), '');
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();

    String title = 'Resource from $domain';
    final tags = <String>['reading_list'];
    int estMinutes = 6;

    // Domain-specific intelligence
    if (domain.contains('github.com')) {
      tags.addAll(['development', 'code']);
      estMinutes = 4;
      if (segments.length >= 2) {
        title = 'GitHub: ${segments[0]}/${segments[1]}';
        if (segments.length >= 4 && segments[2] == 'issues') {
          title = 'GitHub Issue #${segments[3]} (${segments[0]}/${segments[1]})';
        } else if (segments.length >= 4 && segments[2] == 'pull') {
          title = 'GitHub PR #${segments[3]} (${segments[0]}/${segments[1]})';
        }
      }
    } else if (domain.contains('arxiv.org')) {
      tags.addAll(['research', 'paper', 'academic']);
      estMinutes = 15;
      final paperId = segments.isNotEmpty ? segments.last : 'Paper';
      title = 'ArXiv Research Paper: $paperId';
    } else if (domain.contains('kubernetes.io') || domain.contains('docker.com')) {
      tags.addAll(['devops', 'infrastructure', 'docs']);
      estMinutes = 8;
      final topic = segments.isNotEmpty ? _slugToTitle(segments.last) : 'DevOps';
      title = '$domain Documentation: $topic';
    } else if (domain.contains('flutter.dev') || domain.contains('dart.dev')) {
      tags.addAll(['flutter', 'dart', 'mobile']);
      estMinutes = 6;
      final topic = segments.isNotEmpty ? _slugToTitle(segments.last) : 'Docs';
      title = 'Flutter Guide: $topic';
    } else if (domain.contains('medium.com') || domain.contains('substack.com') || domain.contains('dev.to')) {
      tags.addAll(['article', 'thought_leadership']);
      estMinutes = 7;
      final slug = segments.isNotEmpty ? _slugToTitle(segments.last) : 'Article';
      title = '$slug ($domain)';
    } else {
      if (segments.isNotEmpty) {
        final lastSlug = _slugToTitle(segments.last);
        if (lastSlug.length > 3) {
          title = '$lastSlug ($domain)';
        }
      }
      tags.add(domain.split('.').first);
    }

    return UrlMetadataResult(
      rawUrl: url,
      cleanTitle: title,
      estimatedReadingMinutes: estMinutes,
      readingTimeLabel: '$estMinutes-min read',
      derivedTags: tags.toSet().toList(),
      domain: domain,
    );
  }

  static String _slugToTitle(String slug) {
    return slug
        .replaceAll(RegExp(r'[-_]'), ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }
}
