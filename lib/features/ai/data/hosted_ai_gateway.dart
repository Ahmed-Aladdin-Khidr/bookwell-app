import '../../directory/data/clinic_campaign_link.dart';
import 'dart:math';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:dio/dio.dart';
import 'ai_gateway.dart';

typedef AiAttestationReader = Future<String> Function();
String _uuid() {
  final r = Random.secure(), b = List.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final s = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

Map<String, dynamic> _object(dynamic value) {
  if (value is! Map) throw const FormatException('invalid_ai_response');
  return Map<String, dynamic>.from(value);
}

/// Uses the maintained authenticated client. No key/provider endpoint or model
/// output is handled by the app. No retries/fallbacks/navigation side effects.
class HostedAiGateway implements AiGateway, AiClinicLinkGateway {
  HostedAiGateway._({
    required this.dio,
    required this.readAttestation,
    required this.disclosure,
    required this.disclosureDigest,
    required this.uiLocale,
    required this.role,
    this.clinicId,
    this.selectedClinicSlug,
  });
  final Dio dio;
  final AiAttestationReader readAttestation;
  final String uiLocale, role;
  final int? clinicId;
  String? selectedClinicSlug;
  String? _linkLanguage;
  @override
  final AiProviderDisclosure disclosure;
  @override
  final String disclosureDigest;
  static Options get _secure => Options(
    extra: {
      'secure': <Object>[true],
    },
    followRedirects: false,
  );
  static Future<HostedAiGateway> create({
    required Dio dio,
    required AiAttestationReader readAttestation,
    required String uiLocale,
    String role = 'patient_assistant',
    int? clinicId,
    String? selectedClinicSlug,
  }) async {
    final response = await dio.post<dynamic>(
      '/me/ai/configuration',
      data: {'adultConfirmed': true},
      options: _secure,
    );
    final data = _object(response.data), digest = data['disclosureDigest'];
    if (digest is! String || !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException('invalid_ai_disclosure');
    }
    return HostedAiGateway._(
      dio: dio,
      readAttestation: readAttestation,
      disclosure: AiProviderDisclosure.fromJson(_object(data['disclosure'])),
      disclosureDigest: digest,
      uiLocale: uiLocale,
      role: role,
      clinicId: clinicId,
      selectedClinicSlug: selectedClinicSlug,
    );
  }

  @override
  Future<AiPresentation> submit(String message, {String? replyLanguage}) async {
    final token = await readAttestation();
    final Response<dynamic> response;
    try {
      response = await dio.post<dynamic>(
        '/me/ai/turns',
        options: Options(
          extra: {
            'secure': <Object>[true],
          },
          headers: {'X-Firebase-AppCheck': token},
          followRedirects: false,
          receiveTimeout: const Duration(seconds: 45),
        ),
        data: {
          'requestId': _uuid(),
          'message': message,
          'role': role,
          if (clinicId != null) 'clinicId': clinicId,
          if (selectedClinicSlug != null)
            'selectedClinicSlug': selectedClinicSlug,
          'replyLanguage': ?replyLanguage,
          'uiLocale': uiLocale,
          'disclosureDigest': disclosureDigest,
          'adultConfirmed': true,
        },
      );
    } on DioException catch (failure) {
      if (failure.response?.statusCode == 429) throw const AiUsageLimited();
      rethrow;
    }
    final data = _object(response.data);
    if (data['disclosureDigest'] != null &&
        data['disclosureDigest'] != disclosureDigest) {
      throw const FormatException('disclosure_changed');
    }
    switch (data['component']) {
      case 'access_boundary':
        return const AiInformation(AiInformationKind.accessBoundary);
      case 'queue_guidance':
        return const AiInformation(AiInformationKind.queueGuidance);
      case 'clinic_link':
        return AiClinicLinkSelection(
          clinic: PublicClinic.fromJson(_object(data['clinic'])),
          language: data['language'] as String,
        );
      case 'clinic_results':
        _linkLanguage = data['purpose'] == 'clinic_link'
            ? data['language'] as String
            : null;
        return AiClinicChoices(DirectoryPage.fromJson(_object(data['page'])));
      case 'slot_picker':
        return AiSlotChoices(
          slug: data['slug'] as String,
          timezone: data['timezone'] as String,
          page: PublicSlotPage.fromJson(_object(data['page'])),
        );
      case 'appointment_review':
        final clinic = PublicClinic.fromJson(_object(data['clinic']));
        final slot = PublicSlot.fromJson(_object(data['slot']));
        final slots = (data['slots'] as List)
            .map((s) => PublicSlot.fromJson(_object(s)))
            .toList(growable: false);
        return AiBookingSelection(
          slug: clinic.slug,
          slotId: slot.id,
          clinicName: clinic.profile.name,
          clinicNameAr: clinic.profile.nameAr,
          timezone: clinic.timezone,
          slots: slots,
        );
      case 'schedule_list':
        if (role != 'clinic_assistant' || data['clinicId'] != clinicId) {
          throw const FormatException('ai_scope_forbidden');
        }
        return AiScheduleSelection(
          clinicId: clinicId!,
          day: data['day'] as String,
        );
      case 'knowledge_answer':
        final citation = _object(data['citation']);
        final url = Uri.parse(citation['sourceUrl'] as String);
        if (url.scheme != 'https' ||
            (url.host != 'github.com' &&
                !const [
                  'https://ai.google.dev/gemini-api/terms',
                  'https://aistudio.google.com/docs/terms',
                  'https://console.groq.com/docs/your-data',
                ].contains(url.toString())) ||
            (url.host == 'github.com' &&
                !url.path.startsWith(
                  '/Ahmed-Aladdin-Khidr/bookwell-app/blob/',
                )) ||
            url.userInfo.isNotEmpty) {
          throw const FormatException('invalid_ai_source');
        }
        return AiKnowledgeAnswer(
          title: data['title'] as String,
          text: data['text'] as String,
          sourceUrl: url.toString(),
        );
      case 'field_prompt':
        return AiMissingField(
          AiMissingFieldKind.values.byName(data['field'] as String),
        );
      case 'language_choice':
        return const AiInformation(AiInformationKind.languageChoice);
      case 'unsupported_medical':
        return const AiInformation(AiInformationKind.unsupportedMedical);
      default:
        throw const FormatException('invalid_ai_response');
    }
  }

  @override
  Future<AiPresentation> chooseClinic(String slug) async {
    if (!RegExp(
      r'^clinic-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    ).hasMatch(slug)) {
      throw const FormatException('invalid_clinic_choice');
    }
    final clinic = PublicClinic.fromJson(
      _object((await dio.get<dynamic>('/directory/$slug')).data),
    );
    if (_linkLanguage != null) {
      selectedClinicSlug = clinic.slug;
      return AiClinicLinkSelection(clinic: clinic, language: _linkLanguage!);
    }
    final page = PublicSlotPage.fromJson(
      _object((await dio.get<dynamic>('/directory/$slug/availability')).data),
    );
    selectedClinicSlug = clinic.slug;
    return AiSlotChoices(
      slug: clinic.slug,
      timezone: clinic.timezone,
      page: page,
    );
  }

  @override
  Future<Uri> confirmClinicLink(String slug, String language) async {
    if (!['en', 'ar'].contains(language)) {
      throw const FormatException('invalid_link_language');
    }
    final target = ClinicCampaignTarget.forClinic(
      slug,
      arabic: language == 'ar',
    );
    final clinic = PublicClinic.fromJson(
      _object((await dio.get<dynamic>('/directory/$slug')).data),
    );
    if (clinic.slug != slug) throw const FormatException('clinic_changed');
    return target.uri;
  }
}
