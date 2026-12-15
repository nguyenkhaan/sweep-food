import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/auth/presentation/controllers/otp_controller.dart';
import 'package:sweepfood/features/auth/presentation/widgets/auth_form_error.dart';
import 'package:sweepfood/features/auth/presentation/widgets/auth_split_scaffold.dart';

/// Registration-step-2 arguments passed via `GoRouter` `extra`.
typedef OtpArgs = ({String phone, String email, String password});

/// A-03 step 2 — Concept B Culinary Split Hero.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({required this.args, super.key});

  final OtpArgs? args;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _otp = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final args = widget.args;
    if (args == null) return;
    FocusScope.of(context).unfocus();
    await ref
        .read(otpControllerProvider.notifier)
        .submit(
          phone: args.phone,
          password: args.password,
          otp: _otp.text,
          l10n: context.l10n,
        );
  }

  Future<void> _resend() async {
    final args = widget.args;
    if (args == null) return;
    await ref
        .read(otpControllerProvider.notifier)
        .resend(phone: args.phone, l10n: context.l10n);
    if (mounted && ref.read(otpControllerProvider).formError == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.authOtpResent)));
    }
  }

  Widget _digit(int i, {required bool hasError}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active =
        _focus.hasFocus && i == _otp.selection.extentOffset.clamp(0, 5);
    return Container(
      alignment: Alignment.center,
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasError
              ? colors.error
              : active
              ? colors.primary
              : colors.outlineVariant,
          width: active ? 2 : 1,
        ),
      ),
      child: Text(
        i < _otp.text.length ? _otp.text[i] : '',
        style: theme.textTheme.headlineSmall,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final args = widget.args;
    final state = ref.watch(otpControllerProvider);

    return AuthSplitScaffold(
      title: l10n.authOtpTitle,
      subtitle: args == null
          ? l10n.authOtpMissingArgs
          : l10n.authOtpSubtitle(args.email),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (args != null) ...[
            Text(
              l10n.authOtpLabel,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            Gap.gapXs,
            Semantics(
              label: l10n.authOtpLabel,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: TextField(
                      controller: _otp,
                      focusNode: _focus,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onSubmitted: (_) => _submit(),
                      onTap: () => _otp.selection = TextSelection.collapsed(
                        offset: _otp.text.length,
                      ),
                      showCursor: false,
                      style: const TextStyle(color: Colors.transparent),
                      decoration: null,
                    ),
                  ),
                  IgnorePointer(
                    child: ExcludeSemantics(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([_otp, _focus]),
                        builder: (context, _) {
                          return Row(
                            children: [
                              for (var i = 0; i < 6; i++) ...[
                                if (i > 0) const SizedBox(width: Gap.xs),
                                Expanded(
                                  child: _digit(
                                    i,
                                    hasError: state.fieldErrors['otp'] != null,
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (state.fieldErrors['otp'] case final String error)
              AuthFormError(error),
            if (state.formError != null) ...[
              Gap.gapXs,
              AuthFormError(state.formError!),
            ],
            Gap.gapLg,
            AuthPrimaryButton(
              label: l10n.authOtpConfirm,
              loading: state.submitting,
              onPressed: state.submitting ? null : _submit,
            ),
            Gap.gapSm,
            Center(
              child: TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: state.submitting ? null : _resend,
                child: Text(l10n.authOtpResendCta),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
