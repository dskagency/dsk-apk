import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:dsk_bill_app/core/constants/app_defaults.dart';
import 'package:dsk_bill_app/core/theme/app_theme.dart';
import 'package:dsk_bill_app/presentation/state/app_state.dart';
import 'package:dsk_bill_app/presentation/widgets/dsk_logo_widget.dart';
import 'package:dsk_bill_app/presentation/widgets/signature_pad_dialog.dart';
import 'package:dsk_bill_app/services/logo_loader.dart';
import 'package:dsk_bill_app/services/owner_photo_loader.dart';

/// Owner Details & Business Settings screen.
///
/// Protects existing live shop details by keeping fields read-only until the
/// owner taps **EDIT**, and asks for confirmation before saving. Changes apply
/// only to future bills — historical bills retain their original snapshots.
class SettingsScreen extends StatefulWidget {
  final VoidCallback? onOpenAccount;

  const SettingsScreen({super.key, this.onOpenAccount});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();

  late final TextEditingController _companyCtrl;
  late final TextEditingController _ownerCtrl;
  late final TextEditingController _designationCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _websiteCtrl;
  late final TextEditingController _gstinCtrl;
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _nextNoCtrl;
  late final TextEditingController _paddingCtrl;

  String? _defaultSigBase64;
  String? _customLogoBase64;
  String? _ownerPhotoBase64;
  bool _hideOwnerPhoto = false;
  Uint8List? _defaultOwnerPhotoBytes;
  bool _isEditingOwner = false;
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
    _gstinCtrl = TextEditingController(text: s.gstin);
    _prefixCtrl = TextEditingController(text: s.billPrefix);
    _nextNoCtrl = TextEditingController(text: '${s.nextBillNumber}');
    _paddingCtrl = TextEditingController(text: '${s.billNumberPadding}');
    _defaultSigBase64 = s.defaultSignatureBase64;
    _customLogoBase64 = s.customLogoBase64;
    _ownerPhotoBase64 = s.ownerPhotoBase64;
    _hideOwnerPhoto = s.hideOwnerPhoto;
    _checkLogo();
    _loadDefaultOwnerPhoto();
  }

  Future<void> _loadDefaultOwnerPhoto() async {
    final bytes = await OwnerPhotoLoader.loadBytes();
    if (!mounted) return;
    setState(() => _defaultOwnerPhotoBytes = bytes);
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
    _gstinCtrl.dispose();
    _prefixCtrl.dispose();
    _nextNoCtrl.dispose();
    _paddingCtrl.dispose();
    super.dispose();
  }

  Uint8List? _decode(String? encoded) {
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

  Future<void> _pickLogo() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 92,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() => _customLogoBase64 = base64Encode(bytes));
  }

  Future<void> _pickOwnerPhoto() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _ownerPhotoBase64 = base64Encode(bytes);
      _hideOwnerPhoto = false;
    });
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

  Future<void> _confirmAndSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Owner Details?'),
        content: const Text(
          'Your updated business details will apply to FUTURE bills only.\n\n'
          'Existing historical saved bills will keep their original shop details.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(120, 44)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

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
        gstin: _gstinCtrl.text.trim().toUpperCase(),
        billPrefix: _prefixCtrl.text.trim().toUpperCase(),
        nextBillNumber: nextNo < 1 ? 1 : nextNo,
        billNumberPadding: pad,
        defaultSignatureBase64: _defaultSigBase64,
        clearDefaultSignature: _defaultSigBase64 == null,
        customLogoBase64: _customLogoBase64,
        clearCustomLogo: _customLogoBase64 == null,
        ownerPhotoBase64: _ownerPhotoBase64,
        clearOwnerPhoto: _ownerPhotoBase64 == null,
        hideOwnerPhoto: _hideOwnerPhoto,
      );

      await appState.saveSettings(updated);
      if (!mounted) return;
      setState(() => _isEditingOwner = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Saved! New bills will use these updated details. Old bills are unchanged.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancelOwnerEdit() {
    final s = context.read<AppState>().settings;
    setState(() {
      _companyCtrl.text = s.companyName;
      _ownerCtrl.text = s.ownerName;
      _designationCtrl.text = s.designation;
      _addressCtrl.text = s.businessAddress;
      _phoneCtrl.text = s.phone;
      _websiteCtrl.text = s.website;
      _gstinCtrl.text = s.gstin;
      _customLogoBase64 = s.customLogoBase64;
      _ownerPhotoBase64 = s.ownerPhotoBase64;
      _hideOwnerPhoto = s.hideOwnerPhoto;
      _isEditingOwner = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sig = _decode(_defaultSigBase64);
    final customLogoBytes = _decode(_customLogoBase64);
    final ownerText = _ownerCtrl.text.trim().isEmpty
        ? AppDefaults.ownerName
        : _ownerCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner & Bill Settings'),
        actions: [
          if (!_isEditingOwner)
            TextButton.icon(
              onPressed: () => setState(() => _isEditingOwner = true),
              icon: const Icon(Icons.edit_rounded),
              label: const Text('EDIT'),
            )
          else
            TextButton(
              onPressed: _cancelOwnerEdit,
              child: const Text('Cancel'),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Logo card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        DskLogoWidget(
                          size: 70,
                          overrideBytes: customLogoBytes,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                customLogoBytes != null
                                    ? 'Custom Shop Logo Active'
                                    : (_hasLogoAsset
                                        ? 'Original DSK Logo Protected'
                                        : 'Original Logo Slot'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: (_hasLogoAsset ||
                                          customLogoBytes != null)
                                      ? AppTheme.successGreen
                                      : AppTheme.warningAmber,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _isEditingOwner
                                    ? 'Change logo only if required, or keep the original circular DSK logo.'
                                    : 'Tap EDIT above to manually update owner details or shop logo.',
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
                    if (_isEditingOwner) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickLogo,
                              icon: const Icon(Icons.image_outlined),
                              label: const Text('Change Logo'),
                            ),
                          ),
                          if (customLogoBytes != null) ...[
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () =>
                                  setState(() => _customLogoBase64 = null),
                              child: const Text('Use Original'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Owner & Business Details (Locked unless EDIT is tapped)
            Row(
              children: [
                const Expanded(child: _Title('Owner & Shop Details')),
                if (!_isEditingOwner)
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: AppTheme.textMuted,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _companyCtrl,
                      readOnly: !_isEditingOwner,
                      decoration: const InputDecoration(
                        labelText: 'Shop / Company Name *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ownerCtrl,
                      readOnly: !_isEditingOwner,
                      decoration: const InputDecoration(
                        labelText: 'Owner Name *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _designationCtrl,
                      readOnly: !_isEditingOwner,
                      decoration: const InputDecoration(
                        labelText: 'Designation *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _addressCtrl,
                      readOnly: !_isEditingOwner,
                      maxLines: 3,
                      minLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Shop Address *',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneCtrl,
                      readOnly: !_isEditingOwner,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number(s)',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _websiteCtrl,
                      readOnly: !_isEditingOwner,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Website URL *',
                        prefixIcon: Icon(Icons.language_rounded),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _gstinCtrl,
                      readOnly: !_isEditingOwner,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Company GSTIN *',
                        prefixIcon: Icon(Icons.verified_outlined),
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Owner Photograph (Always separate from official DSK Shop Logo!)
            const _Title('Owner Photograph (Separate from Shop Logo)'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 72,
                          height: 84,
                          decoration: BoxDecoration(
                            color: AppTheme.softPink,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppTheme.brandGold,
                              width: 1.8,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _hideOwnerPhoto
                              ? const Center(
                                  child: Icon(
                                    Icons.person_off_outlined,
                                    color: AppTheme.textMuted,
                                    size: 32,
                                  ),
                                )
                              : ((_decode(_ownerPhotoBase64) ??
                                          _defaultOwnerPhotoBytes) !=
                                      null
                                  ? Image.memory(
                                      _decode(_ownerPhotoBase64) ??
                                          _defaultOwnerPhotoBytes!,
                                      fit: BoxFit.cover,
                                    )
                                  : const Center(
                                      child: Icon(
                                        Icons.person_rounded,
                                        color: AppTheme.deepPink,
                                        size: 38,
                                      ),
                                    )),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _hideOwnerPhoto
                                    ? 'Owner Photo Hidden on PDF'
                                    : (_ownerPhotoBase64 != null
                                        ? 'Custom Owner Photo Saved'
                                        : 'Owner Photo Loaded'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                  color: AppTheme.deepPink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Shown next to the signature on future PDFs. Does not replace your shop logo.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickOwnerPhoto,
                          icon: const Icon(Icons.upload_rounded),
                          label: const Text('Upload / Change Photo'),
                        ),
                        if (!_hideOwnerPhoto)
                          OutlinedButton.icon(
                            onPressed: () =>
                                setState(() => _hideOwnerPhoto = true),
                            icon: const Icon(
                              Icons.hide_image_outlined,
                              color: AppTheme.dangerRed,
                            ),
                            label: const Text(
                              'Remove Photo',
                              style: TextStyle(color: AppTheme.dangerRed),
                            ),
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: () => setState(() {
                              _hideOwnerPhoto = false;
                            }),
                            icon: const Icon(Icons.restore_rounded),
                            label: const Text('Show Default Photo'),
                          ),
                      ],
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

            // Default Signature (Defaults visually to Suresh Kumar.D)
            const _Title('Default Owner Signature'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Container(
                      height: 108,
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
                          : Center(
                              child: Text(
                                ownerText.split(' ').take(2).join(' '),
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  fontStyle: FontStyle.italic,
                                  color: Color(0xFF1A237E),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ownerText,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      _designationCtrl.text.trim(),
                      style: const TextStyle(
                        color: AppTheme.primaryPink,
                        fontWeight: FontWeight.w600,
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
                              sig == null ? 'Add Signature' : 'Edit Signature',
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
                              'Clear',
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
            const SizedBox(height: 18),

            if (widget.onOpenAccount != null) ...[
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.softPink,
                    child: Icon(
                      Icons.cloud_sync_rounded,
                      color: AppTheme.deepPink,
                    ),
                  ),
                  title: const Text(
                    'Cloud Sync & Shop Account',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text(
                    'Sync bills between your Android phone and iPhone',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onOpenAccount,
                ),
              ),
              const SizedBox(height: 18),
            ],

            ElevatedButton.icon(
              onPressed: _saving ? null : _confirmAndSave,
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
              label: const Text('SAVE SETTINGS'),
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
