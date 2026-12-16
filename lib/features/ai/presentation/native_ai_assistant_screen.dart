import 'package:intl/intl.dart' show Bidi;
import 'native_ai_clinic_link_proposal.dart';
import 'package:flutter/services.dart';
import 'native_ai_schedule_proposal.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import '../../../core/branding/bookwell_brand.dart';
import 'native_ai_proposal_card.dart';
import '../data/ai_gateway.dart';

/// Native assistant; hosted responses are reviewed by the authenticated backend.
class NativeAiAssistantScreen extends StatefulWidget {
  const NativeAiAssistantScreen({
    super.key,
    required this.gateway,
    this.initialMessage = '',
    required this.ar,
    required this.onReviewBooking,
    this.onReviewSchedule,
  });
  final AiGateway gateway;
  final String initialMessage;
  final bool ar;
  final void Function(String slug, String slotId) onReviewBooking;
  final void Function(int clinicId, String day)? onReviewSchedule;
  @override
  State<NativeAiAssistantScreen> createState() => _ScreenState();
}

class _ScreenState extends State<NativeAiAssistantScreen> {
  final message = TextEditingController();
  late AiProviderDisclosure disclosure;
  late String digest;
  AiPresentation? result;
  bool busy = false;
  int generation = 0;
  String? error;
  String? replyLanguage;
  String t(String en, String ar) => widget.ar ? ar : en;

  String privacyText(String kind, String fallback) {
    if (!widget.ar ||
        disclosure.mode != AiProviderDisclosureModeEnum.hostedApi) {
      return fallback;
    }
    final gemini = disclosure.providerName == 'Google Gemini';
    return switch (kind) {
      'data' =>
        'تُرسل فقط خيارات العيادات العامة وإرشادات المنتج وطلب حجز مختزل محليًا. لا تُرسل رسالتك الأصلية أو بيانات المرضى أو معلومات الاتصال أو هوية الحساب.',
      'retention' =>
        gemini
            ? 'تعالج Google المدخلات والمخرجات وفق شروط الخدمة المجانية. لا ترسل معلومات شخصية أو حساسة.'
            : 'لا تحتفظ Groq بمحتوى الاستدلال افتراضيًا، لكنها قد تحتفظ به للتحقيق في الأعطال أو إساءة الاستخدام لمدة تصل إلى ٣٠ يومًا. لا ندعي تفعيل انعدام الاحتفاظ في الحساب.',
      'training' =>
        gemini
            ? 'قد تُستخدم مدخلات ومخرجات الخدمة المجانية لتحسين منتجات Google ونماذجها، وقد يراجعها أشخاص.'
            : 'راجع سياسة بيانات Groq الحالية. لا نفترض إعدادات خاصة لحساب الخدمة.',
      _ =>
        'تتم المعالجة على خوادم المزود، وليست وكيلًا خاصًا على جهازك. تواصل مع أحمد بشكل خاص لمناقشة وكيل أعمال خاص وفق نطاق مستقل.',
    };
  }

  @override
  void initState() {
    super.initState();
    message.text = widget.initialMessage;
    disclosure = widget.gateway.disclosure;
    digest = widget.gateway.disclosureDigest;
  }

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant NativeAiAssistantScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.gateway, widget.gateway)) {
      generation++;
      message.clear();
      replyLanguage = null;
      result = null;
      error = null;
      busy = false;
      disclosure = widget.gateway.disclosure;
      digest = widget.gateway.disclosureDigest;
    }
  }

  Future<void> run(
    Future<AiPresentation> Function(AiGateway gateway) operation,
  ) async {
    if (busy) return;
    final gateway = widget.gateway;
    final operationGeneration = generation;
    if (gateway.disclosureDigest != digest) {
      setState(() {
        disclosure = gateway.disclosure;
        digest = gateway.disclosureDigest;
        result = null;
        error = t(
          'The AI provider or privacy details changed. Review them before trying again.',
          'تغير المزود أو تفاصيل الخصوصية. راجعها قبل المحاولة مجددًا.',
        );
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final next = await operation(gateway);
      if (!mounted ||
          !identical(widget.gateway, gateway) ||
          operationGeneration != generation) {
        return;
      }
      if (gateway.disclosureDigest != digest) {
        setState(() {
          disclosure = gateway.disclosure;
          digest = gateway.disclosureDigest;
          result = null;
          error = t(
            'Provider details changed. Review them before continuing.',
            'تغيرت تفاصيل المزود. راجعها قبل المتابعة.',
          );
        });
        return;
      }
      setState(() {
        result = next;
        message.clear();
      });
    } catch (failure) {
      if (mounted &&
          identical(widget.gateway, gateway) &&
          operationGeneration == generation) {
        setState(
          () => error = failure is AiUsageLimited
              ? t(
                  'AI usage limit reached. Try again later; you can keep booking directly.',
                  'تم بلوغ حد استخدام الذكاء الاصطناعي. حاول لاحقًا؛ يمكنك متابعة الحجز مباشرة.',
                )
              : t(
                  'We couldn’t complete that request. Your normal booking controls remain available.',
                  'تعذر إكمال الطلب. أدوات الحجز المعتادة متاحة.',
                ),
        );
      }
    } finally {
      if (mounted &&
          identical(widget.gateway, gateway) &&
          operationGeneration == generation) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: widget.ar ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(title: const BookwellBrand()),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              t('Arrange it with Bookwell', 'رتّبها مع Bookwell'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      disclosure.providerName,
                      key: const Key('ai-provider'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(disclosure.modelName),
                    const SizedBox(height: 8),
                    Text(privacyText('data', disclosure.dataSummary)),
                    Text(
                      disclosure.providerName == 'Google Gemini'
                          ? privacyText('training', disclosure.trainingSummary)
                          : privacyText(
                              'retention',
                              disclosure.retentionSummary,
                            ),
                    ),
                    Text(
                      t(
                        'Google App Check verifies app signals to protect AI usage. Account limits apply across IP and VPN changes.',
                        'يتحقق Google App Check من إشارات التطبيق لحماية استخدام الذكاء الاصطناعي. تسري حدود الحساب عبر تغييرات عنوان الشبكة وVPN.',
                      ),
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        t(
                          'Private assistant or feedback?',
                          'مساعد خاص أو اقتراح للتحسين؟',
                        ),
                      ),
                      children: [
                        Text(
                          t(
                            'Clinic owner? Contact Ahmed to discuss a private AI assistant or supporting its development. This app currently uses the disclosed cloud providers; private hosting is a separate project. Ideas or bugs? Get in touch—your feedback helps improve Bookwell.',
                            'هل تدير عيادة؟ تواصل مع أحمد لمناقشة مساعد ذكاء اصطناعي خاص أو دعم تطويره. يستخدم هذا التطبيق حاليًا المزوّدين السحابيين الموضّحين؛ والاستضافة الخاصة مشروع مستقل. لديك فكرة أو بلاغ عن خلل؟ يسعدنا تواصلك لتحسين Bookwell.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        TextButton(
                          onPressed: () => launchUrl(
                            Uri.parse(
                              widget.ar
                                  ? 'https://aladdinpop.com/ar/contact/'
                                  : 'https://aladdinpop.com/contact/',
                            ),
                            mode: LaunchMode.externalApplication,
                          ),
                          child: Text(
                            t(
                              'Contact Ahmed / support development',
                              'تواصل مع أحمد / ادعم التطوير',
                            ),
                          ),
                        ),
                      ],
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        t('Provider and privacy', 'المزود والخصوصية'),
                      ),
                      children: [
                        Text(
                          privacyText('retention', disclosure.retentionSummary),
                        ),
                        Text(
                          privacyText('training', disclosure.trainingSummary),
                        ),
                        Text(
                          privacyText(
                            'processing',
                            disclosure.processingSummary,
                          ),
                        ),
                        for (final url in disclosure.policyUrls)
                          TextButton(
                            onPressed: () => launchUrl(
                              Uri.parse(url),
                              mode: LaunchMode.externalApplication,
                            ),
                            child: Text(
                              t('Read provider policy', 'اقرأ سياسة المزود'),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  error!,
                  key: const Key('ai-error'),
                  semanticsLabel: error,
                ),
              ),
            if (result != null) ...renderResult(context, result!),
            const SizedBox(height: 16),
            Text(t('Reply language', 'لغة الرد')),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in <String?, String>{
                  null: t('Auto', 'تلقائي'),
                  'en': 'English',
                  'ar': 'العربية',
                }.entries)
                  ChoiceChip(
                    key: ValueKey('ai-reply-${option.key ?? 'auto'}'),
                    label: Text(option.value),
                    selected: replyLanguage == option.key,
                    onSelected: busy
                        ? null
                        : (_) => setState(() => replyLanguage = option.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('ai-message'),
              controller: message,
              enabled: !busy,
              maxLength: 1600,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: t('What do you need?', 'ماذا تحتاج؟'),
              ),
            ),
            FilledButton(
              key: const Key('ai-send'),
              onPressed: busy
                  ? null
                  : () {
                      final text = message.text.trim();
                      if (text.isNotEmpty) {
                        FocusScope.of(context).unfocus();
                        run(
                          (g) => g.submit(text, replyLanguage: replyLanguage),
                        );
                      }
                    },
              child: Text(
                busy ? t('Working…', 'جارٍ التنفيذ…') : t('Send', 'إرسال'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  // Generated results select typed components. All controls, prompts, card
  // labels and dates use the current app locale; replyLanguage never drives UI.
  List<Widget> renderResult(
    BuildContext context,
    AiPresentation view,
  ) => switch (view) {
    AiClinicChoices() || AiSlotChoices() || AiBookingSelection() => [
      NativeAiProposalCard(
        key: ObjectKey(view),
        view: view,
        ar: widget.ar,
        busy: busy,
        onReject: () => setState(() => result = null),
        onClinic: (slug) => run((g) => g.chooseClinic(slug)),
        onBooking: (slug, slotId) {
          if (busy) return;
          if (widget.gateway.disclosureDigest != digest) {
            setState(() {
              result = null;
              disclosure = widget.gateway.disclosure;
              digest = widget.gateway.disclosureDigest;
              error = t(
                'Provider details changed. Review them before continuing.',
                'تغيرت تفاصيل المزود. راجعها قبل المتابعة.',
              );
            });
            return;
          }
          setState(() => result = null);
          widget.onReviewBooking(slug, slotId);
        },
      ),
    ],
    AiClinicLinkSelection() => [
      NativeAiClinicLinkProposal(
        key: ValueKey(view),
        view: view,
        ar: widget.ar,
        onReject: () => setState(() => result = null),
        onAccept: widget.gateway is AiClinicLinkGateway
            ? (language) async {
                final gateway = widget.gateway, stamp = generation;
                final uri = await (gateway as AiClinicLinkGateway)
                    .confirmClinicLink(view.clinic.slug, language);
                if (!mounted ||
                    stamp != generation ||
                    !identical(widget.gateway, gateway) ||
                    gateway.disclosureDigest != digest) {
                  throw StateError('context_changed');
                }
                await Clipboard.setData(ClipboardData(text: uri.toString()));
              }
            : null,
      ),
    ],
    AiKnowledgeAnswer(:final title, :final text, :final sourceUrl) => [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                textDirection: Bidi.detectRtlDirectionality(title)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                text,
                textDirection: Bidi.detectRtlDirectionality(text)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => launchUrl(
                  Uri.parse(sourceUrl),
                  mode: LaunchMode.externalApplication,
                ),
                child: Text(t('Read the source', 'اقرأ المصدر')),
              ),
            ],
          ),
        ),
      ),
    ],
    AiInformation(:final kind) => [
      Text(switch (kind) {
        AiInformationKind.languageChoice => t(
          'Choose English or Arabic as the reply language, then send again.',
          'اختر العربية أو الإنجليزية لغةً للرد، ثم أرسل مجددًا.',
        ),
        AiInformationKind.unsupportedMedical => t(
          'This assistant helps with booking only. Use the clinic’s appropriate care channel for medical questions.',
          'يساعد هذا المساعد في الحجز فقط. استخدم قناة الرعاية المناسبة للعيادة للأسئلة الطبية.',
        ),
        AiInformationKind.accessBoundary => t(
          'The assistant cannot access patient names, notes or another clinic’s private records. Use your authorized clinic screens for permitted work.',
          'لا يصل المساعد إلى أسماء المرضى أو ملاحظاتهم أو السجلات الخاصة لعيادة أخرى. استخدم شاشات عيادتك وفق صلاحياتك.',
        ),
        AiInformationKind.queueGuidance => t(
          'A start time cannot be guaranteed. Check your appointment’s current queue screen; estimates can change.',
          'لا يمكن ضمان وقت بدء محدد. راجع شاشة الانتظار الحالية لموعدك؛ قد تتغير التقديرات.',
        ),
      }),
    ],
    AiScheduleSelection() => [
      NativeAiScheduleProposal(
        key: ValueKey(view),
        view: view,
        ar: widget.ar,
        onReject: () => setState(() => result = null),
        onAccept: widget.onReviewSchedule,
      ),
    ],
    AiMissingField(:final field) => [
      Text(switch (field) {
        AiMissingFieldKind.clinic => t(
          'Which clinic would you like?',
          'أي عيادة تفضل؟',
        ),
        AiMissingFieldKind.service => t(
          'Which service do you need?',
          'ما الخدمة المطلوبة؟',
        ),
        AiMissingFieldKind.time => t(
          'What time works for you?',
          'ما الوقت المناسب؟',
        ),
      }),
    ],
  };
}
