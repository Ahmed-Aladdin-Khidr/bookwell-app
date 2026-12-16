import 'package:bookwell/features/directory/data/clinic_campaign_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:bookwell/features/directory/presentation/native_clinic_campaign_entry.dart';

const slug = 'clinic-aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
void main() {
  test(
    'cold and warm route construction strips clinic identifiers from telemetry settings',
    () {
      final cold = initialClinicCampaignRoutes(
        '/go/$slug/',
        (_) => const SizedBox(),
      );
      expect(cold.length, 2);
      expect(cold.last.settings.name, 'clinic');
      expect(cold.last.settings.arguments, isNull);
      final warm = clinicCampaignRoute(
        'https://bookwell.aladdinpop.com/ar/go/$slug/',
      )!;
      expect(warm.settings.name, 'clinic');
      expect(warm.settings.arguments, isNull);
      expect(
        initialClinicCampaignRoutes('/admin/', (_) => const SizedBox()).length,
        1,
      );
    },
  );

  test(
    'EN/AR copy destinations and cold/warm route paths preserve the same public clinic',
    () {
      for (final ar in [false, true]) {
        final target = ClinicCampaignTarget.forClinic(slug, arabic: ar);
        expect(
          target.uri.toString(),
          'https://bookwell.aladdinpop.com/${ar ? 'ar/' : ''}go/$slug/',
        );
        for (final raw in [target.uri.toString(), target.uri.path]) {
          final parsed = ClinicCampaignTarget.tryParse(raw)!;
          expect(parsed.slug, slug);
          expect(parsed.language, ar ? 'ar' : 'en');
        }
      }
    },
  );
  test(
    'campaign values cannot grant routes, roles, credentials or redirect authority',
    () {
      for (final raw in [
        'https://evil.invalid/go/$slug/',
        'http://bookwell.aladdinpop.com/go/$slug/',
        'https://user@bookwell.aladdinpop.com/go/$slug/',
        'https://bookwell.aladdinpop.com:444/go/$slug/',
        '/go/$slug/?role=owner',
        '/go/$slug/?redirect=https://evil.invalid',
        '/go/$slug/#token=private',
        '/go/../admin/',
        '//evil.invalid/go/$slug/',
        '/go/clinic-other/',
        '/go/$slug/?utm_campaign=a&utm_campaign=b',
      ]) {
        expect(ClinicCampaignTarget.tryParse(raw), isNull, reason: raw);
      }
    },
  );
  test(
    'only bounded non-sensitive campaign categories are tolerated as metadata',
    () {
      expect(
        ClinicCampaignTarget.tryParse(
          '/go/$slug/?utm_source=linkedin&utm_medium=social',
        )!.slug,
        slug,
      );
      expect(
        ClinicCampaignTarget.tryParse('/go/$slug/?utm_campaign=${'x' * 81}'),
        isNull,
      );
    },
  );
  test(
    'ad click IDs preserve EN/AR clinic landing but never enter copied links or route telemetry',
    () {
      for (final ar in [false, true]) {
        for (final key in [
          'fbclid',
          'gclid',
          'dclid',
          'msclkid',
          'ttclid',
          'igshid',
        ]) {
          final raw =
              'https://bookwell.aladdinpop.com/${ar ? 'ar/' : ''}go/$slug/?$key=${'x' * 120}&utm_source=facebook';
          final target = ClinicCampaignTarget.tryParse(raw)!;
          expect(target.slug, slug);
          expect(target.language, ar ? 'ar' : 'en');
          expect(target.uri.query, isEmpty);
          final cold = initialClinicCampaignRoutes(
                raw,
                (_) => const SizedBox(),
              ),
              warm = clinicCampaignRoute(raw)!;
          for (final route in [cold.last, warm]) {
            expect(route.settings.name, 'clinic');
            expect(route.settings.arguments, isNull);
          }
        }
      }
      expect(
        ClinicCampaignTarget.tryParse('/go/$slug/?fbclid=${'x' * 513}'),
        isNull,
      );
      expect(
        ClinicCampaignTarget.tryParse('/go/$slug/?fbclid=a&fbclid=b'),
        isNull,
      );
    },
  );
}
