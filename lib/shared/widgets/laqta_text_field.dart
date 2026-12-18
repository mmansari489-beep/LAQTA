import 'package:laqta/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Labeled text field in the app style: thick gold outline on white.
class LaqtaTextField extends StatelessWidget {
  const LaqtaTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.ltr = false,
    this.minLines,
    this.maxLines = 1,
    this.onChanged,
    this.prefixText,
    this.maxLength,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;

  /// Phone numbers and URLs read left-to-right.
  final bool ltr;
  final int? minLines;
  final int? maxLines;
  final ValueChanged<String>? onChanged;

  /// Fixed start text, e.g. +966 before a phone number.
  final String? prefixText;
  final int? maxLength;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label!,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: AppColors.muted,
              ),
            ),
          ),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: ltr ? TextAlign.right : TextAlign.start,
          minLines: minLines,
          maxLines: maxLines,
          onChanged: onChanged,
          maxLength: maxLength,
          autofocus: autofocus,
          cursorColor: AppColors.navy,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            height: 1.5,
            color: AppColors.navy,
          ),
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            prefixText: prefixText,
            prefixStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: AppColors.muted,
            ),
            hintStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
            filled: true,
            fillColor: AppColors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: border(AppColors.gold, 2.5),
            enabledBorder: border(AppColors.gold, 2.5),
            focusedBorder: border(AppColors.navy, 2.5),
          ),
        ),
      ],
    );
  }
}
