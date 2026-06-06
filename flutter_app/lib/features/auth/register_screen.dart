import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

// ignore_for_file: prefer_const_constructors, unnecessary_const

import "../../core/phone/phone_country.dart";
import "auth_controller.dart";
import "auth_phone_field.dart";

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  String _phoneNumber = "";
  bool _isPhoneValid = false;
  bool _agreedToTerms = false;
  bool _confirmedAge13Plus = false;
  bool _acceptedGuidelines = false;

  Future<void> _sendPhoneOtp() async {
    final phone = _phoneNumber.trim();
    if (phone.isEmpty ||
        !_isPhoneValid ||
        !_agreedToTerms ||
        !_confirmedAge13Plus ||
        !_acceptedGuidelines) {
      return;
    }

    FocusScope.of(context).unfocus();

    await ref.read(authControllerProvider.notifier).phoneStart(
          phone,
          ageAttested: true,
          guidelinesAccepted: true,
        );

    final controllerState = ref.read(authControllerProvider);
    if (controllerState.errorMessage != null) {
      // Error will be shown reactively below the button via the build method
      return;
    }

    if (mounted) {
      context.go("/verify-otp");
    }
  }

  @override
  Widget build(BuildContext context) {
    final controllerState = ref.watch(authControllerProvider);
    final bool canProceed =
        _isPhoneValid && _agreedToTerms && _confirmedAge13Plus && _acceptedGuidelines;

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final hPad = MediaQuery.sizeOf(context).width < 360 ? 20.0 : 28.0;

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
              const SizedBox(height: 32),

              // Premium KoinoApp Logo (exact match with LoginScreen)
              Container(
                width: 94,
                height: 94,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.09),
                      blurRadius: 22,
                      offset: const Offset(0, 9),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Image.asset(
                    'assets/images/koino_logo.jpg',
                    width: 94,
                    height: 94,
                    fit: BoxFit.cover,
                  ),
                ),
              ),

              const SizedBox(height: 22),

              const Text(
                "KoinoApp",
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.4,
                  color: Colors.black87,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                "Faith • Community • Growth",
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 26),

              // Prominent heading + subtitle (matches reference style user requested)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Text(
                    "Create account",
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 14),
                  child: const Text(
                    "Enter your phone to get started",
                    style: const TextStyle(fontSize: 15, color: Color(0xFF757575)),
                  ),
                ),
              ),

              AuthPhoneField(
                height: 72,
                initialCountryCode: detectInitialCountryCode(),
                onChanged: (complete, valid) {
                  setState(() {
                    _phoneNumber = complete;
                    _isPhoneValid = valid;
                  });
                },
              ),

              const SizedBox(height: 8),

              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    "We'll send a 6-digit code to this number",
                    style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // COPPA: 13+ attestation (required for new accounts)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _confirmedAge13Plus,
                    onChanged: (v) => setState(() => _confirmedAge13Plus = v ?? false),
                    activeColor: const Color(0xFF006D5B),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Text(
                        "I confirm that I am 13 years of age or older.",
                        style: TextStyle(fontSize: 13, color: Colors.black87, height: 1.35),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _acceptedGuidelines,
                    onChanged: (v) => setState(() => _acceptedGuidelines = v ?? false),
                    activeColor: const Color(0xFF006D5B),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Text(
                        "I have read and agree to the KoinoApp Community Guidelines.",
                        style: TextStyle(fontSize: 13, color: Colors.black87, height: 1.35),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Terms and Privacy checkbox (required)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _agreedToTerms,
                    onChanged: (v) => setState(() => _agreedToTerms = v ?? false),
                    activeColor: const Color(0xFF006D5B),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.35),
                          children: const [
                            TextSpan(text: "I agree to KoinoApp's "),
                            TextSpan(
                              text: "Terms of Service",
                              style: TextStyle(color: Color(0xFF006D5B), fontWeight: FontWeight.w500),
                            ),
                            TextSpan(text: " and "),
                            TextSpan(
                              text: "Privacy Policy",
                              style: TextStyle(color: Color(0xFF006D5B), fontWeight: FontWeight.w500),
                            ),
                            TextSpan(text: "."),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Primary action button (pill style matching LoginScreen)
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: (controllerState.isLoading || !canProceed)
                      ? null
                      : _sendPhoneOtp,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF006D5B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 0,
                  ),
                  child: controllerState.isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          "Create account",
                          style: TextStyle(
                            fontSize: 16.2,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                ),
              ),

              if (controllerState.errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  _friendlyError(controllerState.errorMessage!),
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 14,
                    height: 1.35,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],

              const SizedBox(height: 36),

              TextButton(
                onPressed: () => context.go("/login"),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[700],
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 14.5, color: Colors.grey[700]),
                    children: const [
                      TextSpan(text: "Already have an account? "),
                      TextSpan(
                        text: "Sign in",
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF006D5B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  "By creating an account, you agree to receive SMS for verification purposes. Message and data rates may apply.",
                  style: TextStyle(fontSize: 11, color: Colors.grey[500], height: 1.3),
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  String _friendlyError(String raw) {
    if (raw.contains("resend_cooldown")) return "Please wait a moment before requesting another code.";
    if (raw.contains("challenge_locked")) return "Too many attempts. Please wait before trying again.";
    if (raw.contains("otp_invalid")) return "The code you entered is incorrect.";
    if (raw.contains("challenge_invalid")) return "The code has expired or is invalid. Please request a new one.";
    if (raw.contains("age_not_attested")) {
      return "Age confirmation is required. Confirm you are 13 or older.";
    }
    if (raw.contains("guidelines_not_accepted")) {
      return "Please accept the Community Guidelines to continue.";
    }
    if (raw.contains("phone_already_registered")) {
      return "This number already has an account. Please sign in instead.";
    }
    if (raw.contains("invalid_phone")) {
      return "Enter a valid phone number with country code.";
    }
    return raw;
  }
}
