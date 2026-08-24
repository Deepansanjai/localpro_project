import 'dart:convert';
import 'package:flutter/material.dart';

/// Clean, neutral professional avatar widget.
/// Renders real uploaded photo if available; otherwise renders a dignified
/// initial/trade icon fallback with "No profile photo" design—never fake/AI images.
class ProfessionalAvatar extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final double radius;
  final IconData? fallbackIcon;
  final Color? backgroundColor;
  final Color? textColor;
  final Border? border;

  const ProfessionalAvatar({
    super.key,
    this.photoUrl,
    required this.name,
    this.radius = 24,
    this.fallbackIcon,
    this.backgroundColor,
    this.textColor,
    this.border,
  });

  bool get _hasRealPhoto =>
      photoUrl != null &&
      photoUrl!.trim().isNotEmpty &&
      !photoUrl!.contains('unsplash.com') &&
      !photoUrl!.contains('placeholder') &&
      !photoUrl!.contains('demo');

  String _getInitials(String rawName) {
    final clean = rawName.trim();
    if (clean.isEmpty) return 'P';
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      final f = parts[0].isNotEmpty ? parts[0][0].toUpperCase() : '';
      final s = parts[1].isNotEmpty ? parts[1][0].toUpperCase() : '';
      return '$f$s';
    }
    return clean[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final initials = _getInitials(name);
    final bg = backgroundColor ?? const Color(0xFF1E293B); // Sleek slate navy
    final fg = textColor ?? Colors.white;

    Widget avatarContent;

    if (_hasRealPhoto) {
      final url = photoUrl!.trim();
      if (url.startsWith('data:image')) {
        // Base64 Data URL
        try {
          final base64Str = url.split(',').last;
          final bytes = base64Decode(base64Str);
          avatarContent = Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildFallback(initials, bg, fg),
          );
        } catch (_) {
          avatarContent = _buildFallback(initials, bg, fg);
        }
      } else {
        // Network Image URL (Firebase Storage or verified bucket)
        avatarContent = Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildFallback(initials, bg, fg),
          loadingBuilder: (ctx, child, progress) {
            if (progress == null) return child;
            return Container(
              width: size,
              height: size,
              color: const Color(0xFFF1F5F9),
              child: Center(
                child: SizedBox(
                  width: radius * 0.8,
                  height: radius * 0.8,
                  child: const CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0B1953)),
                ),
              ),
            );
          },
        );
      }
    } else {
      avatarContent = _buildFallback(initials, bg, fg);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: border ?? Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
      ),
      child: ClipOval(
        child: avatarContent,
      ),
    );
  }

  Widget _buildFallback(String initials, Color bg, Color fg) {
    return Container(
      color: bg,
      child: Center(
        child: fallbackIcon != null && radius < 20
            ? Icon(fallbackIcon, size: radius, color: fg)
            : Text(
                initials,
                style: TextStyle(
                  color: fg,
                  fontSize: radius * 0.82,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
      ),
    );
  }
}
