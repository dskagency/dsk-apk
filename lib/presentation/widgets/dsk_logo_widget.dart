import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/services/logo_loader.dart';

/// Displays the exact, unmodified official DSK Agency logo inside a clean
/// gold-and-black framed box.
///
/// If the owner has not yet copied `dsk_logo.png` into `assets/images/`,
/// shows a subtle reminder frame rather than inventing a replacement logo.
class DskLogoWidget extends StatefulWidget {
  final double size;
  final bool showBorder;
  final Uint8List? overrideBytes;

  const DskLogoWidget({
    super.key,
    this.size = 64,
    this.showBorder = true,
    this.overrideBytes,
  });

  @override
  State<DskLogoWidget> createState() => _DskLogoWidgetState();
}

class _DskLogoWidgetState extends State<DskLogoWidget> {
  Uint8List? _bytes;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bytes = await LogoLoader.loadBytes();
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final decoration = widget.showBorder
        ? BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.brandGold, width: 2),
          )
        : null;

    final effectiveBytes = widget.overrideBytes ?? _bytes;
    if (!_loaded && widget.overrideBytes == null) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: decoration,
      );
    }

    if (effectiveBytes != null && effectiveBytes.isNotEmpty) {
      return Container(
        width: widget.size,
        height: widget.size,
        padding: const EdgeInsets.all(2),
        decoration: widget.showBorder
            ? BoxDecoration(
                color: Colors.black,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.brandGold, width: 2),
              )
            : const BoxDecoration(
                color: Colors.black,
                shape: BoxShape.circle,
              ),
        child: Image.memory(
          effectiveBytes,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      );
    }

    // Subtle slot prompting owner to place the original unmodified logo asset.
    return Container(
      width: widget.size,
      height: widget.size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.brandBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.brandGold, width: 2),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_outlined,
              color: AppTheme.brandGold,
              size: widget.size * 0.36,
            ),
            const SizedBox(height: 2),
            const Text(
              'DSK LOGO',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.brandGoldLight,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
