import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/dsk_logo_widget.dart';
import 'package:dsk_bill_app/presentation/widgets/signature_pad_dialog.dart';
import 'package:dsk_bill_app/services/logo_loader.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _companyCtrl;
  late final TextEditingController _ownerCtrl;
  late final TextEditingController _designationCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _websiteCtrl;
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _nextNoCtrl;
  late final TextEditingController _paddingCtrl;

  String? _defaultSigBase64;
  bool _saving = false;
  bool _hasLogoAsset = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>().settings;
    _companyCtrl = TextEditingController(text: s.companyName);
    _ownerCtrl = TextEditingController(text: s.ownerName);
    _designationCtrl = TextEditingController(text: s.designation);
    _addressCtrl = TextEditingController(text: s.businessAddress);
    _phoneCtrl = TextEditingController(text: s.phone);
    _websiteCtrl = TextEditingController(text: s.website);
    _prefixCtrl = TextEditingController(text: s.billPrefix);
    _nextNoCtrl = TextEditingController(text: '${s.nextBillNumber}');
    _paddingCtrl = TextEditingController(text: '${s.billNumberPadding}');
    _defaultSigBase64 = s.defaultSignatureBase64;
    _checkLogo();
  }

  Future<void> _checkLogo() async {
    final bytes = await LogoLoader.loadBytes();
    if (!mounted) return;
    setState(() => _hasLogoAsset = bytes != null && bytes.isNotEmpty);
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _ownerCtrl.dispose();
    _designationCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _websiteCtrl.dispose();
    _prefixCtrl.dispose();
    _nextNoCtrl.dispose();
    _paddingCtrl.dispose();
    super.dispose();
  }

  Uint8List? get _sigBytes {
    final encoded = _defaultSigBase64;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  String _previewNumber() {
    final prefix = _prefixCtrl.text.trim().toUpperCase();
    final next = int.tryParse(_nextNoCtrl.text.trim()) ?? 1;
    final pad = (int.tryParse(_paddingCtrl.text.trim()) ?? 3).clamp(1, 8);
    final padded = (next < 1 ? 1 : next).toString().padLeft(pad, '0');
    return prefix.isEmpty ? padded : '$prefix-$padded';
  }

  Future<void> _captureDefaultSignature() async {
    final bytes = await SignaturePadDialog.show(
      context,
      title: 'Default Owner Signature',
      companyName: _companyCtrl.text.trim().isEmpty
          ? AppDefaults.companyName
          : _companyCtrl.text.trim(),
      ownerName: _ownerCtrl.text.trim().isEmpty
          ? AppDefaults.ownerName
          : _ownerCtrl.text.trim(),
      designation: _designationCtrl.text.trim().isEmpty
          ? AppDefaults.designation
          : _designationCtrl.text.trim(),
    );
    if (bytes != null) {
      setState(() => _defaultSigBase64 = base64Encode(bytes));
    }
  }

  Future<void> _saveSettings() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      final appState = context.read<AppState>();
      final nextNo = int.tryParse(_nextNoCtrl.text.trim()) ?? 1;
      final pad = (int.tryParse(_paddingCtrl.text.trim()) ?? 3).clamp(1, 8);

      final updated = appState.settings.copyWith(
        companyName: _companyCtrl.text.trim(),
        ownerName: _ownerCtrl.text.trim(),
        designation: _designationCtrl.text.trim(),
        businessAddress: _addressCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        website: _websiteCtrl.text.trim(),
        billPrefix: _prefixCtrl.text.trim().toUpperCase(),
        nextBillNumber: nextNo < 1 ? 1 : nextNo,
        billNumberPadding: pad,
        defaultSignatureBase64: _defaultSigBase64,
        clearDefaultSignature: _defaultSigBase64 == null,
      );

      await appState.saveSettings(updated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Business settings saved! New bills will use these updated details.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sig = _sigBytes;
    return Scaffold(
      appBar: AppBar(title: const Text('Business Settings')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Logo status card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const DskLogoWidget(size: 68),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _hasLogoAsset
                                ? 'Official Logo Loaded'
                                : 'Place Original Logo File',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: _hasLogoAsset
                                  ? AppTheme.successGreen
                                  : AppTheme.warningAmber,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _hasLogoAsset
                                ? 'Loaded unmodified from ${LogoLoader.resolvedAssetPath ?? "assets/images/dsk_logo.png"}'
                                : 'Copy your exact unmodified logo to assets/images/dsk_logo.png so it appears in the app and PDF bills.',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Company & Owner Info
            const _Title('Business Information'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _companyCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Company Name *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ownerCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Owner Name *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _designationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Designation *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _addressCtrl,
                      maxLines: 3,
                      minLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Business Address *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number (Optional)',
                        hintText: 'Leave blank to hide on bill',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _websiteCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Website URL *',
                        prefixIcon: Icon(Icons.language_rounded),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Bill Numbering
            const _Title('Bill Numbering'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _prefixCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Prefix',
                              hintText: 'DSK',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _nextNoCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Next No.',
                            ),
                            validator: (v) {
                              final n = int.tryParse(v ?? '');
                              return (n == null || n < 1) ? 'Min 1' : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _paddingCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Digits',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.softPink,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Next Generated Bill No.: ${_previewNumber()}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.deepPink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Default Signature
            const _Title('Default Owner Signature'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Container(
                      height: 110,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderPink),
                      ),
                      child: sig != null
                          ? Padding(
                              padding: const EdgeInsets.all(8),
                              child: Image.memory(sig, fit: BoxFit.contain),
                            )
                          : const Center(
                              child: Text(
                                'No default signature saved yet',
                                style: TextStyle(color: AppTheme.textMuted),
                              ),
                            ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _captureDefaultSignature,
                            icon: const Icon(Icons.draw_rounded),
                            label: Text(
                              sig == null ? 'Create Signature' : 'Sign Again',
                            ),
                          ),
                        ),
                        if (sig != null) ...[
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () =>
                                setState(() => _defaultSigBase64 = null),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppTheme.dangerRed,
                            ),
                            label: const Text(
                              'Remove',
                              style: TextStyle(color: AppTheme.dangerRed),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppTheme.dangerRed),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            ElevatedButton.icon(
              onPressed: _saving ? null : _saveSettings,
              icon: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: const Text('SAVE BUSINESS SETTINGS'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: AppTheme.deepPink,
      ),
    );
  }
}
