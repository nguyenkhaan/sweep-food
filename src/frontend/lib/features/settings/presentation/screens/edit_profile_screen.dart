import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/primary_button.dart';
import 'package:sweepfood/features/auth/presentation/controllers/avatar_image.dart';
import 'package:sweepfood/features/auth/presentation/controllers/edit_profile_controller.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/auth/presentation/widgets/auth_form_error.dart';
import 'package:sweepfood/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:sweepfood/features/auth/presentation/widgets/kitchen_avatar.dart';

/// P-01a — edit the signed-in user's display name (Concept B · Format 1).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({this.pickAvatar = false, super.key});

  final bool pickAvatar;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _name;
  String? _accountId;
  String? _avatar;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionControllerProvider).asData?.value?.user;
    _accountId = user?.id;
    _name = TextEditingController(text: user?.name ?? '');
    if (widget.pickAvatar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickAvatar();
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    if (_picking || _accountId == null) return;
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      if (await file.length() > avatarInputLimit) {
        throw const FormatException('Image too large');
      }
      final encoded = encodeAvatarJpeg(await file.readAsBytes());
      if (!mounted) return;
      if (ref.read(sessionControllerProvider).asData?.value?.user.id != _accountId) {
        throw const FormatException('Account changed');
      }
      setState(() => _avatar = encoded);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.avatarInvalid)),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    if (_picking || _accountId == null ||
        ref.read(editProfileControllerProvider).submitting) return;
    FocusScope.of(context).unfocus();
    final ok = await ref
        .read(editProfileControllerProvider.notifier)
        .submit(
          name: _name.text,
          l10n: context.l10n,
          avatarJpegBase64: _avatar,
          expectedUserId: _accountId,
        );
    if (ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.editProfileSaved)));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(editProfileControllerProvider);

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: context.colors.surface,
        body: Column(
          children: [
            EmeraldSplitHeader(title: l10n.editProfileTitle),
            Expanded(
              child: SafeArea(
                top: false,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.lg,
                    Gap.sm,
                    Gap.lg,
                    Gap.xl,
                  ),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(Gap.md),
                      decoration: BoxDecoration(
                        color: context.colors.surfaceContainerLowest,
                        borderRadius: Radii.brXl,
                        border: Border.all(color: context.sweep.hairline),
                        boxShadow: Shadows.e1,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: _avatar == null
                                ? KitchenAvatar(name: _name.text, size: 80)
                                : CircleAvatar(
                                    radius: 40,
                                    backgroundImage: MemoryImage(base64Decode(_avatar!)),
                                  ),
                          ),
                          TextButton(
                            onPressed: state.submitting || _picking ? null : _pickAvatar,
                            child: Text(l10n.avatarChoose),
                          ),
                          AuthTextField(
                            label: l10n.editProfileNameLabel,
                            controller: _name,
                            hintText: l10n.authFullNameHint,
                            prefixIcon: AppIcons.profile,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            errorText: state.fieldErrors['name'],
                          ),
                          if (state.formError != null) ...[
                            Gap.gapXs,
                            AuthFormError(state.formError!),
                          ],
                          Gap.gapLg,
                          PrimaryButton(
                            label: l10n.commonSave,
                            loading: state.submitting,
                            onPressed: state.submitting || _picking || _accountId == null
                                ? null
                                : _submit,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
