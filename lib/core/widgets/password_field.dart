import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Reusable PasswordField widget for Login, Registration, Change Password, and Reset Password.
/// Provides:
/// - Password visibility toggle (eye / eye-off) as suffixIcon
/// - Preserved cursor position and text when toggling
/// - Tooltip + semantics ('Show password' / 'Hide password')
/// - Consistent Centenary Navy & Gold styling
/// - Optional password strength helper text
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.labelText = 'Password',
    this.hintText,
    this.helperText,
    this.prefixIcon,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.autofillHints = const [AutofillHints.password],
    this.textInputAction = TextInputAction.done,
    this.focusNode,
    this.enabled = true,
    this.showStrengthHint = false,
  });

  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final String? helperText;
  final Widget? prefixIcon;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final Iterable<String>? autofillHints;
  final TextInputAction textInputAction;
  final FocusNode? focusNode;
  final bool enabled;
  final bool showStrengthHint;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  void _toggleObscure() {
    setState(() {
      _obscure = !_obscure;
      // Preserve cursor position across visibility toggle
      final currentSelection = widget.controller.selection;
      if (currentSelection.isValid) {
        widget.controller.selection = currentSelection;
      }
    });
  }

  String? _computeStrengthHelper(String text) {
    if (text.isEmpty) return 'Minimum 6 characters';
    final hasLetters = RegExp(r'[A-Za-z]').hasMatch(text);
    final hasDigits = RegExp(r'\d').hasMatch(text);
    final hasSpecial = RegExp(r'[^A-Za-z0-9]').hasMatch(text);

    if (text.length < 6) {
      return 'Too short (${text.length}/6 characters)';
    } else if (text.length >= 8 && hasLetters && hasDigits && hasSpecial) {
      return 'Strong password';
    } else if (text.length >= 6 && hasLetters && hasDigits) {
      return 'Good password';
    } else {
      return 'Moderate: add letters, numbers & symbols';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        final dynamicHelper = widget.showStrengthHint
            ? _computeStrengthHelper(value.text)
            : widget.helperText;

        return TextFormField(
          key: widget.key,
          controller: widget.controller,
          focusNode: widget.focusNode,
          enabled: widget.enabled,
          obscureText: _obscure,
          autofillHints: widget.autofillHints,
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onFieldSubmitted,
          onChanged: widget.onChanged,
          decoration: InputDecoration(
            labelText: widget.labelText,
            hintText: widget.hintText,
            helperText: dynamicHelper,
            prefixIcon: widget.prefixIcon,
            suffixIcon: IconButton(
              icon: Icon(
                _obscure ? Icons.visibility : Icons.visibility_off,
                color: AppColors.heritageGold,
              ),
              tooltip: _obscure ? 'Show password' : 'Hide password',
              onPressed: widget.enabled ? _toggleObscure : null,
            ),
          ),
          validator: widget.validator,
        );
      },
    );
  }
}
