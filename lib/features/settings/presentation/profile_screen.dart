import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';

/// Halaman Edit Profil bersih bergaya WhatsApp iOS 26:
/// - Foto profil lingkaran di tengah atas (tanpa warna latar / banner)
/// - Baris edit bersih dengan ikon garis: Nama Lengkap, Username, dan Bio.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final ImagePicker _picker = ImagePicker();
  String? _localAvatarFile;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          _localAvatarFile = prefs.getString('zetrax_avatar_path');
        });
      }
    } catch (_) {}
  }

  Future<void> _pickAvatarPhoto() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('zetrax_avatar_path', picked.path);
      if (mounted) {
        setState(() => _localAvatarFile = picked.path);
      }
    } catch (_) {}
  }

  Future<void> _editField({
    required String title,
    required String initialValue,
    required Future<void> Function(String value) onSave,
  }) async {
    final result = await AdaptiveAlertDialog.inputShow(
      context: context,
      title: title,
      input: AdaptiveAlertDialogInput(
        placeholder: title,
        initialValue: initialValue,
      ),
      actions: [
        AlertAction(
          title: context.tr('Batal', 'Cancel'),
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: context.tr('Simpan', 'Save'),
          style: AlertActionStyle.primary,
          onPressed: () {},
        ),
      ],
    );
    if (result != null && result.trim().isNotEmpty) {
      await onSave(result.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pref = ref.watch(userPreferencesProvider).asData?.value;
    final fullName = pref?.displayName ?? 'Al';
    final username = pref?.username ?? 'al_zetrax';
    final bio = pref?.bio ?? 'Mengatur uang dengan tenang';
    final initials = fullName.trim().isNotEmpty
        ? fullName.trim().substring(0, 1).toUpperCase()
        : 'Z';

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;
    final hasValidFile =
        _localAvatarFile != null && File(_localAvatarFile!).existsSync();

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Edit Profil', 'Edit Profile'),
        useNativeToolbar: true,
      ),
      body: ListView(
        physics: PlatformInfo.isIOS
            ? const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              )
            : const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          topPad,
          AppSpacing.screenPadding,
          36,
        ),
        children: [
          // Centered Circle Avatar (No background banner / no color preset picker)
          StaggeredEntrance(
            index: 0,
            child: Center(
              child: InteractiveTapScale(
                onTap: _pickAvatarPhoto,
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      width: 104,
                      height: 104,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.brand, // Pure solid color
                        shape: BoxShape.circle,
                        image: hasValidFile
                            ? DecorationImage(
                                image: FileImage(File(_localAvatarFile!)),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: hasValidFile
                          ? null
                          : Text(
                              initials,
                              style: AppTypography.largeTitle.copyWith(
                                color: Colors.white,
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr('Edit Foto', 'Edit Photo'),
                      style: AppTypography.subheadlineEmphasized.copyWith(
                        color: c.brand,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Clean Grouped Identity Fields (Line Icons, "Nama Lengkap", Username, Bio)
          StaggeredEntrance(
            index: 1,
            child: Material(
              color: c.surface,
              borderRadius: AppSpacing.brCard,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _ProfileFieldRow(
                    icon: CupertinoIcons.person,
                    label: context.tr('Nama Lengkap', 'Full Name'),
                    value: fullName,
                    onTap: () => _editField(
                      title: context.tr('Ubah Nama Lengkap', 'Change Full Name'),
                      initialValue: fullName,
                      onSave: (v) => ref
                          .read(financeRepositoryProvider)
                          .updateUserPreferences(displayName: v),
                    ),
                  ),
                  _ProfileFieldRow(
                    icon: CupertinoIcons.at,
                    label: 'Username',
                    value: '@$username',
                    onTap: () => _editField(
                      title: context.tr('Ubah Username', 'Change Username'),
                      initialValue: username,
                      onSave: (v) => ref
                          .read(financeRepositoryProvider)
                          .updateUserPreferences(
                            username: v.replaceAll('@', '').toLowerCase(),
                          ),
                    ),
                  ),
                  _ProfileFieldRow(
                    icon: CupertinoIcons.info_circle,
                    label: 'Bio',
                    value: bio,
                    showDivider: false,
                    onTap: () => _editField(
                      title: context.tr('Ubah Bio', 'Change Bio'),
                      initialValue: bio,
                      onSave: (v) => ref
                          .read(financeRepositoryProvider)
                          .updateUserPreferences(bio: v),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileFieldRow extends StatelessWidget {
  const _ProfileFieldRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        InteractiveTapScale(
          pressedScale: 0.985,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 22, color: c.ink),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppTypography.caption.copyWith(color: c.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: AppTypography.body.copyWith(color: c.ink),
                      ),
                    ],
                  ),
                ),
                Icon(CupertinoIcons.chevron_right, size: 16, color: c.muted),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
      ],
    );
  }
}
