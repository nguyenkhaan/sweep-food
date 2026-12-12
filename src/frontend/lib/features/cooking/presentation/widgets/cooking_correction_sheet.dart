import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_correction.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_history_controller.dart';

class CookingCorrectionSheet extends ConsumerStatefulWidget {
  const CookingCorrectionSheet({
    required this.sessionId,
    required this.batchId,
    super.key,
  });
  final String sessionId;
  final String batchId;

  static Future<bool?> show(
    BuildContext context,
    String sessionId,
    String batchId,
  ) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        CookingCorrectionSheet(sessionId: sessionId, batchId: batchId),
  );

  @override
  ConsumerState<CookingCorrectionSheet> createState() =>
      _CookingCorrectionSheetState();
}

class _CookingCorrectionSheetState
    extends ConsumerState<CookingCorrectionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  late Future<CookingCorrection> _loading;
  bool _busy = false;
  bool _failed = false;
  double? _submitted;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _loading = ref
        .read(cookingHistoryControllerProvider.notifier)
        .correction(widget.sessionId, widget.batchId);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit(CookingCorrection data) async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    final value =
        _submitted ?? double.parse(_amount.text.trim().replaceAll(',', '.'));
    _submitted = value;
    setState(() => _busy = true);
    try {
      await ref
          .read(cookingHistoryControllerProvider.notifier)
          .correct(widget.sessionId, widget.batchId, data.current, value);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: FutureBuilder<CookingCorrection>(
          future: _loading,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.correctionLoadFailed),
                  TextButton(
                    onPressed: () => setState(_load),
                    child: Text(l10n.commonRetry),
                  ),
                ],
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snapshot.requireData;
            return Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.correctionTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(l10n.correctionHint),
                  const SizedBox(height: 12),
                  Text(
                    '${l10n.correctionCurrent}: ${formatQuantity(data.current, data.unit)}',
                  ),
                  Text(
                    '${l10n.correctionStock}: ${formatQuantity(data.stock, data.unit)}',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _amount,
                    enabled: !_busy && !_failed,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: l10n.correctionActual,
                      suffixText: data.unit.label,
                    ),
                    validator: (text) {
                      final value = double.tryParse(
                        (text ?? '').trim().replaceAll(',', '.'),
                      );
                      if (value == null ||
                          !value.isFinite ||
                          value < 0 ||
                          value > data.current + data.stock ||
                          (value - data.current).abs() < 1e-9) {
                        return l10n.correctionInvalid;
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) => _submit(data),
                  ),
                  if (_failed)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(l10n.correctionFailed),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : () => _submit(data),
                    child: Text(_failed ? l10n.commonRetry : l10n.commonSave),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
