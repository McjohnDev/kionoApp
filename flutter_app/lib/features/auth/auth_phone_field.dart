import "package:flutter/material.dart";
import "package:intl_phone_field/intl_phone_field.dart";

/// Phone input tuned for narrow screens (avoids horizontal overflow).
class AuthPhoneField extends StatelessWidget {
  const AuthPhoneField({
    super.key,
    required this.initialCountryCode,
    required this.onChanged,
    this.height = 68,
  });

  final String initialCountryCode;
  final void Function(String completeNumber, bool isValid) onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SizedBox(
          height: height,
          width: constraints.maxWidth,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF7F7F7),
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.hardEdge,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: constraints.maxWidth,
                height: height,
                child: IntlPhoneField(
                  decoration: const InputDecoration(
                    hintText: "Enter phone number",
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 6, vertical: 14),
                  ),
                  initialCountryCode: initialCountryCode,
                  flagsButtonPadding: const EdgeInsets.only(left: 2, right: 0),
                  dropdownIcon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Colors.grey[700],
                    size: 18,
                  ),
                  onChanged: (phone) {
                    final valid = phone.isValidNumber();
                    onChanged(phone.completeNumber, valid);
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
