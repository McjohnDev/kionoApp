import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

// ignore_for_file: prefer_const_constructors

import "../../core/phone/phone_country.dart";
import "auth_controller.dart";
import "auth_phone_field.dart";

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  String _phoneNumber = '';
  bool _isPhoneValid = false;

  Future<void> _sendPhoneOtp() async {
    final phone = _phoneNumber.trim();
    if (phone.isEmpty) return;

    FocusScope.of(context).unfocus();

    try {
      await ref.read(authControllerProvider.notifier).phoneStart(phone);

      final controllerState = ref.read(authControllerProvider);
      if (controllerState.errorMessage != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_friendlyError(controllerState.errorMessage!)),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      if (mounted) {
        context.go("/verify-otp");
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controllerState = ref.watch(authControllerProvider);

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
              const SizedBox(height: 24),

              // Premium KoinoApp Logo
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

              const SizedBox(height: 28),

              // Elegant form card (sophisticated social-app style)
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Login with your phone",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 14),

                      AuthPhoneField(
                        initialCountryCode: detectInitialCountryCode(),
                        onChanged: (complete, valid) {
                          setState(() {
                            _phoneNumber = complete;
                            _isPhoneValid = valid;
                          });
                        },
                      ),

                      const SizedBox(height: 18),

                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: (controllerState.isLoading || !_isPhoneValid)
                              ? null
                              : _sendPhoneOtp,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF006D5B),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                            elevation: 0,
                          ),
                          child: controllerState.isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  "Continue with Phone",
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (controllerState.errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  _friendlyError(controllerState.errorMessage!),
                  style: const TextStyle(color: Colors.red, fontSize: 14, height: 1.35),
                  textAlign: TextAlign.center,
                ),
              ],

              const SizedBox(height: 20),

              TextButton(
                onPressed: () => context.go("/register"),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[700],
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 14.5, color: Colors.grey[700]),
                    children: const [
                      TextSpan(text: "Don't have an account? "),
                      TextSpan(
                        text: "Register",
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF006D5B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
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
    if (raw.contains("phone_not_registered")) {
      return "No account for this number. Please create an account first.";
    }
    if (raw.contains("invalid_phone")) {
      return "Enter a valid phone number with country code.";
    }
    return raw;
  }
}
