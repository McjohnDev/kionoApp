import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../core/network/auth_interface.dart";
import "auth_controller.dart";

class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key});

  @override
  ConsumerState<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _otpCtrl = TextEditingController();
  final _totpCtrl = TextEditingController();
  final FocusNode _otpFocusNode = FocusNode();
  int _resendSeconds = 0;
  Timer? _resendTimer;
  bool _confirmedAge13Plus = false;
  bool _acceptedGuidelines = false;

  @override
  void initState() {
    super.initState();
    _otpCtrl.addListener(_onOtpChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final authState = ref.read(authControllerProvider);
        if (authState.isRegistrationFlow) {
          setState(() {
            _confirmedAge13Plus = true;
            _acceptedGuidelines = true;
          });
        }
        if (authState.isPhoneFlow) {
          _startResendCooldownFromTime(authState.resendAvailableAt);
        }
      }
    });
  }

  @override
  void dispose() {
    _otpCtrl.removeListener(_onOtpChanged);
    _otpCtrl.dispose();
    _totpCtrl.dispose();
    _otpFocusNode.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  void _onOtpChanged() {
    if (mounted) setState(() {});
  }

  void _startResendCooldownFromTime(DateTime? availableAt) {
    _resendTimer?.cancel();

    if (availableAt == null) {
      setState(() => _resendSeconds = 60);
    } else {
      final remaining = availableAt.difference(DateTime.now()).inSeconds;
      setState(() => _resendSeconds = remaining > 0 ? remaining : 0);
    }

    if (_resendSeconds <= 0) return;

    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendSeconds--;
        if (_resendSeconds <= 0) {
          timer.cancel();
        }
      });
    });
  }

  Future<void> _resendCode() async {
    final controller = ref.read(authControllerProvider.notifier);
    final authState = ref.read(authControllerProvider);
    final isPhone = authState.isPhoneFlow;

    if (isPhone) {
      await controller.resendPhoneOtp();
    } else {
      final challengeId = authState.challengeId;
      if (challengeId != null) {
        await ref.read(authApiProvider).resendOtp(challengeId);
      }
    }

    // Restart cooldown using fresh resendAvailableAt from state
    final freshState = ref.read(authControllerProvider);
    _startResendCooldownFromTime(freshState.resendAvailableAt);

    final error = ref.read(authControllerProvider).errorMessage;
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(error)), backgroundColor: Colors.red),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("New code sent!"), backgroundColor: Colors.green),
      );
    }
  }

  Future<void> _verifyCode() async {
    final code = _otpCtrl.text.trim();
    if (code.length != 6) return;

    final controller = ref.read(authControllerProvider.notifier);

    FocusScope.of(context).unfocus();

    await controller.phoneVerifyOtp(
      otpCode: code,
      deviceName: "koino-flutter",
      ageAttested: _confirmedAge13Plus,
      guidelinesAccepted: _acceptedGuidelines,
      totpCode: _totpCtrl.text.trim().isEmpty ? null : _totpCtrl.text.trim(),
    );

    final afterState = ref.read(authControllerProvider);
    if (mounted && afterState.errorMessage == null) {
      _showSuccessFeedback();
    }
  }

  String _getMaskedPhone(String? phone) {
    if (phone == null || phone.isEmpty) return "your phone";
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) return phone;

    // Nice masking for common international numbers (e.g. +237612345678 → +237 6•• ••• 678)
    final prefix = digits.length > 3 ? digits.substring(0, 3) : digits;
    final last3 = digits.substring(digits.length - 3);
    final middle = '•' * (digits.length - 6).clamp(3, 5);
    return '+$prefix $middle $last3';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final isPhoneFlow = state.isPhoneFlow;
    final maskedPhone = _getMaskedPhone(state.phone);
    final showConsent = isPhoneFlow &&
        !state.requiresTwoFa &&
        !state.isExistingUser &&
        !state.isRegistrationFlow;
    final consentOk = !showConsent || (_confirmedAge13Plus && _acceptedGuidelines);
    final totpOk = !state.requiresTwoFa || _totpCtrl.text.trim().length == 6;
    final canVerify = _otpCtrl.text.trim().length == 6 && !state.isLoading && consentOk && totpOk;

    final hPad = MediaQuery.sizeOf(context).width < 360 ? 20.0 : 28.0;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 16 + bottomInset),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 28),

              // Premium KoinoApp Logo (slightly smaller than auth screens)
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.09),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(
                    'assets/images/koino_logo.jpg',
                    width: 78,
                    height: 78,
                    fit: BoxFit.cover,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                "KoinoApp",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.1,
                  color: Colors.black87,
                ),
              ),

              const SizedBox(height: 28),

              // Heading
              const Text(
                "Enter verification code",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 8),

              Text(
                "Code sent to $maskedPhone",
                style: TextStyle(fontSize: 15, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 32),

              // 6-digit segmented OTP input (premium feel)
              _SixDigitOtpField(
                controller: _otpCtrl,
                focusNode: _otpFocusNode,
                enabled: !state.isLoading,
              ),

              const SizedBox(height: 20),

              if (state.requiresTwoFa) ...[
                TextField(
                  controller: _totpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  enabled: !state.isLoading,
                  decoration: InputDecoration(
                    labelText: "Authenticator code (2FA)",
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    counterText: "",
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
              ],

              if (showConsent) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _confirmedAge13Plus,
                      onChanged: state.isLoading
                          ? null
                          : (v) => setState(() => _confirmedAge13Plus = v ?? false),
                      activeColor: const Color(0xFF006D5B),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          state.isRegistrationFlow
                              ? "I confirm that I am 13 years of age or older."
                              : "I confirm that I am 13+ (required when creating a new account).",
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _acceptedGuidelines,
                      onChanged: state.isLoading
                          ? null
                          : (v) => setState(() => _acceptedGuidelines = v ?? false),
                      activeColor: const Color(0xFF006D5B),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Text(
                          "I agree to the KoinoApp Community Guidelines (required for new accounts).",
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],

              // Verify button (pill style matching Login/Register)
              SizedBox(
                height: 56,
                width: double.infinity,
                child: FilledButton(
                  onPressed: (state.isLoading || !canVerify) ? null : _verifyCode,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF006D5B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 0,
                  ),
                  child: state.isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          "Verify code",
                          style: TextStyle(
                            fontSize: 16.2,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                ),
              ),

              if (state.errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  _friendlyError(state.errorMessage!),
                  style: TextStyle(
                    color: Colors.red[700],
                    fontSize: 14,
                    height: 1.35,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],

              const SizedBox(height: 36),

              // Resend section (Wrap avoids ~12px right overflow on narrow phones)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    "Didn't receive the code? ",
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  GestureDetector(
                    onTap: _resendSeconds > 0 ? null : _resendCode,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: Text(
                        _resendSeconds > 0
                            ? "Resend in ${_resendSeconds}s"
                            : "Resend code",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _resendSeconds > 0
                              ? Colors.grey[500]
                              : const Color(0xFF006D5B),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // Change number / go back — clear pending challenge so router won't bounce back here
              TextButton(
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).cancelPhoneVerification();
                  if (!context.mounted) return;
                  final dest = state.isRegistrationFlow ? "/register" : "/login";
                  context.go(dest);
                },
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[600],
                ),
                child: Text(
                  isPhoneFlow ? "Use a different number" : "Back to login",
                  style: const TextStyle(fontSize: 14),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  String _friendlyError(String raw) {
    if (raw.contains("resend_cooldown")) {
      return "Please wait a moment before requesting another code.";
    }
    if (raw.contains("challenge_locked")) {
      return "Too many attempts. Please wait before trying again.";
    }
    if (raw.contains("otp_invalid")) {
      return "The code you entered is incorrect.";
    }
    if (raw.contains("challenge_invalid")) {
      return "The code has expired or is invalid. Please request a new one.";
    }
    if (raw.contains("age_not_attested")) {
      return "Please check the 13+ box below, then tap Verify again.";
    }
    if (raw.contains("guidelines_not_accepted")) {
      return "Please accept the Community Guidelines below, then tap Verify again.";
    }
    return raw;
  }

  void _showSuccessFeedback() {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Center(
          child: ScaleTransition(
            scale: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutBack,
            ),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 36),
              padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 32),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 32,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Large animated green checkmark
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 620),
                    curve: Curves.elasticOut,
                    builder: (context, value, child) {
                      return Transform.scale(
                        scale: value,
                        child: Container(
                          width: 82,
                          height: 82,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE8F5E9),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Color(0xFF006D5B),
                            size: 52,
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    "Welcome to KoinoApp!",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 10),

                  Text(
                    "You're all set. Let's get you started.",
                    style: TextStyle(
                      fontSize: 15.5,
                      color: Colors.grey[600],
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    // Auto close dialog — router redirect will handle the rest (preferences or home)
    Future.delayed(const Duration(milliseconds: 2050), () {
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }
    });
  }
}

/// Premium 6-digit segmented OTP input field.
/// Visual boxes + single backing controller for excellent paste + keyboard behavior.
class _SixDigitOtpField extends StatelessWidget {
  const _SixDigitOtpField({
    required this.controller,
    required this.focusNode,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const digitCount = 6;
        const gap = 6.0;
        // Fixed 46px boxes + 8px gaps overflow by 12px on ~304px-wide content (TECNO).
        final boxWidth =
            ((constraints.maxWidth - gap * (digitCount - 1)) / digitCount).clamp(36.0, 46.0);
        final fontSize = boxWidth < 42 ? 20.0 : 22.0;

        return GestureDetector(
          onTap: () => focusNode.requestFocus(),
          child: AbsorbPointer(
            absorbing: !enabled,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: 0.0,
                  child: SizedBox(
                    width: 1,
                    height: 1,
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        counterText: "",
                      ),
                      style: const TextStyle(fontSize: 1),
                      onChanged: (_) {},
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(digitCount, (index) {
                    final text = controller.text;
                    final char = index < text.length ? text[index] : "";
                    final isFilled = char.isNotEmpty;

                    return Padding(
                      padding: EdgeInsets.only(right: index < digitCount - 1 ? gap : 0),
                      child: Container(
                        width: boxWidth,
                        height: 56,
                        decoration: BoxDecoration(
                          color: isFilled ? const Color(0xFFF7F7F7) : Colors.white,
                          border: Border.all(
                            color: isFilled
                                ? const Color(0xFF006D5B).withValues(alpha: 0.4)
                                : Colors.grey.shade300,
                            width: isFilled ? 1.8 : 1.2,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          char,
                          style: TextStyle(
                            fontSize: fontSize,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
