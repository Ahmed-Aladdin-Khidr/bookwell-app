import '../../ai/presentation/native_ai_entry.dart';
import '../../push/data/push_providers.dart';
import '../../guide/presentation/native_workspace_guide.dart';
import '../../notifications/presentation/native_notification_action.dart';
import '../../../core/analytics/usage_preferences_sheet.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import '../../../core/analytics/native_usage_provider.dart';
import '../../directory/presentation/native_directory_screen.dart';
import '../../profile/presentation/native_profile_panel.dart';
import '../../../core/branding/bookwell_brand.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/i18n/app_language.dart';
import '../data/auth_gateway.dart';
import '../data/auth_providers.dart';

enum AuthMode { signIn, signUp, recovery }

class NativeAuthScreen extends ConsumerStatefulWidget {
  const NativeAuthScreen({super.key, this.patientAccess = false});
  final bool patientAccess;
  @override
  ConsumerState<NativeAuthScreen> createState() => _NativeAuthScreenState();
}

class _NativeAuthScreenState extends ConsumerState<NativeAuthScreen> {
  final _form = GlobalKey<FormState>(),
      _email = TextEditingController(),
      _password = TextEditingController();
  AuthMode _mode = AuthMode.signIn;
  bool _busy = false, _showPassword = false;
  String? _message;
  bool _error = false;
  bool get ar => ref.read(appLanguageProvider) == 'ar';
  String text(String en, String arabic) => ar ? arabic : en;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _change(AuthMode mode) {
    ref.read(nativeAuthUsageScreenProvider.notifier).show(switch (mode) {
      AuthMode.signIn => UsageEventScreenEnum.signin,
      AuthMode.signUp => UsageEventScreenEnum.signup,
      AuthMode.recovery => UsageEventScreenEnum.recovery,
    });
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _mode = mode;
      _password.clear();
      _message = null;
      _error = false;
      _showPassword = false;
    });
  }

  Future<void> _run(
    Future<void> Function(AuthGateway) action, {
    String? success,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _error = false;
    });
    try {
      final gateway = await ref.read(authGatewayProvider.future);
      await action(gateway);
      if (mounted) {
        _password.clear();
        if (success != null) setState(() => _message = success);
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() {
          _error = true;
          _message = switch (error.code) {
            'network-request-failed' => text(
              'Check your connection and try again.',
              'تحقق من اتصالك ثم حاول مجددًا.',
            ),
            'too-many-requests' => text(
              'Please wait a little before trying again.',
              'انتظر قليلًا قبل المحاولة مجددًا.',
            ),
            'invalid-credential' ||
            'wrong-password' ||
            'user-not-found' => text(
              'Check your email and password, then try again.',
              'تحقق من البريد وكلمة المرور ثم حاول مجددًا.',
            ),
            'weak-password' || 'password-does-not-meet-requirements' => text(
              'Use a password that meets the requirements.',
              'استخدم كلمة مرور تستوفي المتطلبات.',
            ),
            _ => text(
              'We couldn’t complete that request. Please try again.',
              'تعذّر إكمال الطلب. حاول مجددًا.',
            ),
          };
        });
      }
    } on GoogleSignInException catch (error) {
      if (mounted) {
        setState(() {
          _error = true;
          _message = error.code == GoogleSignInExceptionCode.canceled
              ? text('Sign-in was cancelled.', 'تم إلغاء تسجيل الدخول.')
              : text(
                  'Google sign-in is unavailable. Please try again.',
                  'تسجيل الدخول عبر Google غير متاح. حاول مجددًا.',
                );
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = true;
          _message = text(
            'We couldn’t complete that request. Please try again.',
            'تعذّر إكمال الطلب. حاول مجددًا.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final email = _email.text.trim(), password = _password.text;
    FocusManager.instance.primaryFocus?.unfocus();
    _run(
      (gateway) => switch (_mode) {
        AuthMode.signIn => gateway.signIn(email, password),
        AuthMode.signUp => gateway.signUp(email, password),
        AuthMode.recovery => gateway.recover(email),
      },
      success: _mode == AuthMode.recovery
          ? text(
              'If an account exists for this email, you’ll receive a reset link.',
              'إذا كان هناك حساب بهذا البريد فستصلك رسالة لاستعادة كلمة المرور.',
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(appLanguageProvider),
        identity = ref.watch(authIdentityProvider);
    final pushIdentity = identity.asData?.value;
    if (pushIdentity?.verified == true) {
      ref.listen(nativePushLifecycleProvider(pushIdentity!.uid), (_, next) {
        if (next.asData != null && mounted) {
          // Ignore all supplied notification destinations; open the current inbox.
          Navigator.of(
            context,
          ).pushNamed('notifications', arguments: pushIdentity.uid);
        }
      });
    }
    final isArabic = language == 'ar';
    return NativeGuideHost(
      uid: identity.asData?.value?.verified == true
          ? identity.asData!.value!.uid
          : null,
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(
            title: const BookwellBrand(),
            actions: [
              const NativeAiAction(),
              const NativeGuideTarget(
                target: 'notifications',
                child: NativeNotificationAction(),
              ),
              UsageLanguageAction(enabled: !_busy),
              const UsagePrivacyAction(),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NativeGuideTarget(
                        target: 'clinics',
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              settings: const RouteSettings(name: 'directory'),
                              builder: (_) => const NativeDirectoryScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.search),
                          label: Text(text('Browse clinics', 'تصفح العيادات')),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        text(
                          widget.patientAccess
                              ? 'Your booking starts here.'
                              : 'Manage your clinic.',
                          widget.patientAccess
                              ? 'حجزك يبدأ من هنا.'
                              : 'أدِر عيادتك.',
                        ),
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        text(
                          widget.patientAccess
                              ? 'Sign in to use your booking assistant and manage your appointments.'
                              : 'Sign in for your clinic workspace, team and schedule.',
                          widget.patientAccess
                              ? 'سجّل الدخول لاستخدام مساعد الحجز ومتابعة مواعيدك.'
                              : 'سجّل الدخول لمساحة عمل عيادتك وفريقك وجدولك.',
                        ),
                      ),
                      const SizedBox(height: 28),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: identity.when(
                            loading: () => Semantics(
                              label: text(
                                'Loading sign-in',
                                'جارٍ تحميل تسجيل الدخول',
                              ),
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            error: (error, stack) => Column(
                              children: [
                                Text(
                                  text(
                                    'We couldn’t load sign-in. Check your connection.',
                                    'تعذّر تحميل تسجيل الدخول. تحقق من اتصالك.',
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: () =>
                                      ref.invalidate(authGatewayProvider),
                                  child: Text(text('Try again', 'حاول مجددًا')),
                                ),
                              ],
                            ),
                            data: (user) => user == null
                                ? _formContent(context)
                                : _accountContent(user),
                          ),
                        ),
                      ),
                      if (_message != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: Semantics(
                            liveRegion: true,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: _error
                                    ? const Color(0xfffff0ec)
                                    : const Color(0xffe4f2ed),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _message!,
                                style: TextStyle(
                                  color: _error
                                      ? const Color(0xff8a3026)
                                      : const Color(0xff214348),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountContent(AuthIdentity user) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Icon(
        Icons.check_circle_outline,
        size: 48,
        color: Color(0xff176b64),
      ),
      const SizedBox(height: 20),
      Text(
        user.verified
            ? text('You’re signed in', 'تم تسجيل الدخول')
            : text('Check your email', 'تحقق من بريدك الإلكتروني'),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 12),
      Text(
        user.verified
            ? text(
                'Manage your profile and clinic workspace.',
                'أدر ملفك الشخصي ومساحة عمل عيادتك.',
              )
            : text(
                'Verify your email before opening your clinic workspace.',
                'أكّد بريدك الإلكتروني قبل فتح مساحة عمل العيادة.',
              ),
      ),
      if (user.verified) const NativeAiAction(compact: false),
      if (user.verified)
        NativeProfilePanel(key: ValueKey(user.uid), uid: user.uid),
      if (!user.verified) ...[
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _run((gateway) async {
                  final updated = await gateway.refresh();
                  if (updated != null && !updated.verified && mounted) {
                    setState(
                      () => _message = text(
                        'Your email is not verified yet. Open the link in your inbox, then try again.',
                        'لم يتم تأكيد بريدك بعد. افتح الرابط في الرسالة ثم حاول مجددًا.',
                      ),
                    );
                  }
                }),
          child: Text(text('I’ve verified my email', 'أكّدت بريدي الإلكتروني')),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _run(
                  (gateway) => gateway.verify(),
                  success: text(
                    'Verification email sent. Check your inbox.',
                    'تم إرسال رسالة التأكيد. تحقق من بريدك.',
                  ),
                ),
          child: Text(
            text('Resend verification email', 'إعادة إرسال رسالة التأكيد'),
          ),
        ),
      ],
      const SizedBox(height: 16),
      TextButton(
        onPressed: _busy
            ? null
            : () => _run((gateway) async {
                final uid = ref.read(authIdentityProvider).asData?.value?.uid;
                if (uid != null) {
                  try {
                    await ref
                        .read(nativePushControllerProvider)
                        .disable(uid, ref.read(nativePushBackendProvider(uid)))
                        .timeout(const Duration(seconds: 5));
                  } catch (_) {
                    /* Sign-out must still clear private account access. */
                  }
                }
                try {
                  await gateway.signOut();
                } finally {
                  if (mounted) {
                    _email.clear();
                    _password.clear();
                  }
                }
              }),
        child: Text(text('Sign out', 'تسجيل الخروج')),
      ),
    ],
  );
  Widget _formContent(BuildContext context) => AutofillGroup(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              switch (_mode) {
                AuthMode.signIn => text('Welcome back', 'أهلًا بعودتك'),
                AuthMode.signUp => text('A simpler start', 'بداية أكثر سهولة'),
                AuthMode.recovery => text(
                  'Let’s get you back in',
                  'لنساعدك على العودة',
                ),
              },
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 16),
          if (_mode != AuthMode.recovery) ...[
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run((gateway) => gateway.google()),
              child: Text(
                text('Continue with Google', 'المتابعة باستخدام Google'),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                text('or use your email', 'أو استخدم بريدك الإلكتروني'),
              ),
            ),
            const SizedBox(height: 20),
          ],
          TextFormField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            maxLength: 254,
            decoration: InputDecoration(
              labelText: text('Email address', 'البريد الإلكتروني'),
              counterText: '',
            ),
            validator: (value) =>
                value != null &&
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim())
                ? null
                : text(
                    'Enter a valid email address.',
                    'أدخل بريدًا إلكترونيًا صحيحًا.',
                  ),
          ),
          const SizedBox(height: 20),
          if (_mode != AuthMode.recovery) ...[
            TextFormField(
              key: ValueKey(_mode),
              controller: _password,
              enabled: !_busy,
              obscureText: !_showPassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              maxLength: 4096,
              autofillHints: [
                _mode == AuthMode.signUp
                    ? AutofillHints.newPassword
                    : AutofillHints.password,
              ],
              decoration: InputDecoration(
                labelText: text('Password', 'كلمة المرور'),
                counterText: '',
                suffixIcon: IconButton(
                  tooltip: _showPassword
                      ? text('Hide password', 'إخفاء كلمة المرور')
                      : text('Show password', 'إظهار كلمة المرور'),
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              validator: (value) =>
                  value == null ||
                      value.isEmpty ||
                      (_mode == AuthMode.signUp && value.length < 12)
                  ? text(
                      'Enter your password; new passwords need at least12 characters.',
                      'أدخل كلمة المرور؛ كلمة المرور الجديدة تتطلب 12 حرفًا على الأقل.',
                    )
                  : null,
            ),
            if (_mode == AuthMode.signUp) ...[
              const SizedBox(height: 12),
              Text(
                text(
                  'Use at least12 characters, up to4,096.',
                  'استخدم 12 حرفًا على الأقل، بحد أقصى 4096 حرفًا.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 24),
          ],
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(
              _busy
                  ? text('Please wait…', 'يرجى الانتظار…')
                  : switch (_mode) {
                      AuthMode.signIn => text('Sign in', 'تسجيل الدخول'),
                      AuthMode.signUp => text('Create account', 'إنشاء حساب'),
                      AuthMode.recovery => text(
                        'Send reset link',
                        'إرسال رابط الاستعادة',
                      ),
                    },
            ),
          ),
          if (_mode == AuthMode.signIn) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy ? null : () => _change(AuthMode.recovery),
              child: Text(text('Forgot password?', 'نسيت كلمة المرور؟')),
            ),
            const Divider(),
            TextButton(
              onPressed: _busy ? null : () => _change(AuthMode.signUp),
              child: Text(text('Create account', 'إنشاء حساب')),
            ),
          ] else ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy ? null : () => _change(AuthMode.signIn),
              child: Text(text('Back to sign in', 'العودة لتسجيل الدخول')),
            ),
          ],
        ],
      ),
    ),
  );
}
