import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:electiva_movil/core/theme/app_colors.dart';
import 'package:electiva_movil/core/theme/app_text_styles.dart';

class AnimatedInput extends StatefulWidget {
  const AnimatedInput({
    super.key,
    required this.label,
    required this.controller,
    this.icon,
    this.suffixIcon,
    this.obscureText = false,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.onFieldSubmitted,
    this.onChanged,
    this.enabled = true,
    this.maxLines = 1,
    this.hint,
    this.autofocus = false,
    this.focusNode,
    this.initialValue,
  });

  final String label;
  final TextEditingController controller;
  final IconData? icon;
  final IconData? suffixIcon;
  final bool obscureText;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final int maxLines;
  final String? hint;
  final bool autofocus;
  final FocusNode? focusNode;
  final String? initialValue;

  @override
  State<AnimatedInput> createState() => _AnimatedInputState();
}

class _AnimatedInputState extends State<AnimatedInput>
    with SingleTickerProviderStateMixin {
  late final FocusNode _focusNode;
  late final AnimationController _borderController;
  late final Animation<double> _borderAnimation;
  bool _obscured = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
    _focusNode = widget.focusNode ?? FocusNode();
    _borderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _borderAnimation = CurvedAnimation(
      parent: _borderController,
      curve: Curves.easeOut,
    );
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    if (widget.focusNode == null) _focusNode.dispose();
    _borderController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    final hasFocus = _focusNode.hasFocus;
    setState(() => _focused = hasFocus);
    if (hasFocus) {
      _borderController.forward();
      HapticFeedback.selectionClick();
    } else {
      _borderController.reverse();
    }
  }

  void _toggleObscure() {
    HapticFeedback.selectionClick();
    setState(() => _obscured = !_obscured);
  }

  Color get _borderColor {
    if (!widget.enabled) return AppColors.border.withValues(alpha: 0.4);
    if (_focused) return AppColors.primary;
    return AppColors.border;
  }

  Color get _iconColor {
    if (_focused) return AppColors.primary;
    return AppColors.textSecondary;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _borderAnimation,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: _focused
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(
                        alpha: 0.12 * _borderAnimation.value,
                      ),
                      blurRadius: 16,
                      spreadRadius: -2,
                    ),
                  ]
                : null,
          ),
          child: child,
        );
      },
      child: TextFormField(
        controller: widget.controller,
        focusNode: _focusNode,
        obscureText: _obscured,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        onFieldSubmitted: widget.onFieldSubmitted,
        onChanged: widget.onChanged,
        enabled: widget.enabled,
        maxLines: widget.obscureText ? 1 : widget.maxLines,
        autofocus: widget.autofocus,
        style: AppTextStyles.bodyMedium.copyWith(
          color: widget.enabled
              ? AppColors.textPrimary
              : AppColors.textSecondary,
        ),
        validator: widget.validator,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          // Animated border via decoration override
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: _borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: AppColors.primary,
              width: 1.5,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.error),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: AppColors.error,
              width: 1.5,
            ),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: AppColors.border.withValues(alpha: 0.4),
            ),
          ),
          filled: true,
          fillColor: widget.enabled
              ? AppColors.surfaceLight
              : AppColors.surface,
          floatingLabelStyle: AppTextStyles.caption.copyWith(
            color: _focused ? AppColors.primary : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
          labelStyle: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
          // Animated prefix icon
          prefixIcon: widget.icon != null
              ? AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  child: Icon(widget.icon, color: _iconColor, size: 20),
                )
              : null,
          // Suffix: toggle visibility or custom icon
          suffixIcon: widget.obscureText
              ? GestureDetector(
                  onTap: _toggleObscure,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      _obscured
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      key: ValueKey(_obscured),
                      color: _iconColor,
                      size: 20,
                    ),
                  ),
                )
              : widget.suffixIcon != null
                  ? Icon(widget.suffixIcon, color: _iconColor, size: 20)
                  : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
        ),
      ),
    );
  }
}
