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
    if (uri.queryParametersAll.keys.any(
          (key) => !['utm_source', 'utm_medium', 'utm_campaign'].contains(key),
        ) ||
        uri.queryParametersAll.values.any(
          (values) => values.length != 1 || values.single.length > 80,
        )) {
      return null;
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
