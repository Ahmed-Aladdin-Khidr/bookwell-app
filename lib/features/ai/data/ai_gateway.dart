import 'package:bookwell_sdk/bookwell_sdk.dart';

/// Authenticated, backend-projected results only. Never construct these from raw
/// model output. Components carry semantic kinds/data, never model-authored CTA
/// labels or a UI locale override. The renderer localizes controls using the app
/// UI language, independently of conversation/reply language.
/// The existing booking feature owns final review and execution.
sealed class AiPresentation {
  const AiPresentation();
}

class AiClinicChoices extends AiPresentation {
  const AiClinicChoices(this.page);
  final DirectoryPage page;
}

class AiSlotChoices extends AiPresentation {
  const AiSlotChoices({
    required this.slug,
    required this.timezone,
    required this.page,
  });
  final String slug, timezone;
  final PublicSlotPage page;
}

class AiBookingSelection extends AiPresentation {
  const AiBookingSelection({
    required this.slug,
    required this.slotId,
    required this.clinicName,
    required this.clinicNameAr,
    required this.timezone,
    required this.slots,
  });
  final String slug, slotId, clinicName, clinicNameAr, timezone;

  /// Current server-projected public options. Never accept model-authored IDs.
  final List<PublicSlot> slots;
}

class AiMissingField extends AiPresentation {
  const AiMissingField(this.field);
  final AiMissingFieldKind field;
}

enum AiMissingFieldKind { clinic, service, time }

abstract interface class AiGateway {
  /// The host must bind this gateway to the current authenticated actor. Changing
  /// identity requires disposing it and the screen, not reusing a conversation.
  AiProviderDisclosure get disclosure;
  String get disclosureDigest;

  /// Explicit reply preference is independent of the app UI locale. Null asks
  /// the backend to detect conservatively or request clarification.
  Future<AiPresentation> submit(String message, {String? replyLanguage});
  Future<AiPresentation> chooseClinic(String slug);
}

class AiScheduleSelection extends AiPresentation {
  const AiScheduleSelection({required this.clinicId, required this.day});
  final int clinicId;
  final String day;
}

enum AiInformationKind {
  languageChoice,
  unsupportedMedical,
  accessBoundary,
  queueGuidance,
}

class AiInformation extends AiPresentation {
  const AiInformation(this.kind);
  final AiInformationKind kind;
}

class AiKnowledgeAnswer extends AiPresentation {
  const AiKnowledgeAnswer({
    required this.title,
    required this.text,
    required this.sourceUrl,
  });
  final String title, text, sourceUrl;
}

class AiClinicLinkSelection extends AiPresentation {
  const AiClinicLinkSelection({required this.clinic, required this.language});
  final PublicClinic clinic;
  final String language;
}

abstract interface class AiClinicLinkGateway {
  Future<Uri> confirmClinicLink(String slug, String language);
}

class AiUsageLimited implements Exception {
  const AiUsageLimited();
}
