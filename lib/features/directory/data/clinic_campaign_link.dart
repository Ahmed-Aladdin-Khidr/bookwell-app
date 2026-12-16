import '../../../app_policy.dart';

/// Public clinic destination only. No private IDs, role, token, arbitrary URL or
/// booking instructions can be supplied by a campaign link.
class ClinicCampaignTarget {
  const ClinicCampaignTarget._(this.slug, this.language);
  final String slug, language;
  static final _slug = RegExp(
    r'^clinic-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  static final _path = RegExp(
    r'^/(ar/)?go/(clinic-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/?$',
  );
  static ClinicCampaignTarget forClinic(String slug, {required bool arabic}) {
    if (!_slug.hasMatch(slug)) throw const FormatException('invalid_clinic');
    return ClinicCampaignTarget._(slug, arabic ? 'ar' : 'en');
  }

  static ClinicCampaignTarget? tryParse(String raw) {
    if (raw.length > 2048) {
      return null;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.fragment.isNotEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort) {
      return null;
    }
    if (uri.hasScheme || uri.hasAuthority) {
      if (uri.scheme != 'https' || uri.host != AppPolicy.marketingHost) {
        return null;
      }
    }
    const campaigns = {'utm_source', 'utm_medium', 'utm_campaign'};
    // Ad platforms append click IDs. Discard them; only the public path selects
    // a clinic, and neither the target URI nor navigation telemetry retains IDs.
    const discardedClickIds = {
      'fbclid',
      'gclid',
      'dclid',
      'msclkid',
      'ttclid',
      'igshid',
    };
    for (final entry in uri.queryParametersAll.entries) {
      final limit = campaigns.contains(entry.key)
          ? 80
          : discardedClickIds.contains(entry.key)
          ? 512
          : 0;
      if (limit == 0 ||
          entry.value.length != 1 ||
          entry.value.single.length > limit) {
        return null;
      }
    }
    final match = _path.firstMatch(uri.path);
    return match == null
        ? null
        : ClinicCampaignTarget._(
            match.group(2)!,
            match.group(1) == null ? 'en' : 'ar',
          );
  }

  Uri get uri => Uri.https(
    AppPolicy.marketingHost,
    '${language == 'ar' ? '/ar' : ''}/go/$slug/',
  );
}
