import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

class SafetySyncBanner extends ConsumerStatefulWidget {
  const SafetySyncBanner({super.key});
  @override
  ConsumerState<SafetySyncBanner> createState() => _SafetySyncBannerState();
}

class _SafetySyncBannerState extends ConsumerState<SafetySyncBanner> {
  SafetySyncConflict? _reviewed;
  bool _busy = false;
  bool _error = false;

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(safetySyncControllerProvider);
    final status = sync.isLoading || sync.hasError ? null : sync.asData?.value;
    if (status == SafetySyncStatus.clear) return const SizedBox.shrink();
    final l10n = context.l10n;
    final conflict = status == SafetySyncStatus.conflict
        ? ref.read(safetySyncControllerProvider.notifier).conflict
        : null;
    final differences = <(String, bool, dynamic, bool, dynamic)>[];
    void compare(Map<String, dynamic> server, Map<String, dynamic> local, String path) {
      final keys = {...server.keys, ...local.keys}.toList()..sort();
      for (final key in keys) {
        final name = path.isEmpty ? key : '$path.$key';
        final hasServer = server.containsKey(key);
        final hasLocal = local.containsKey(key);
        final a = server[key];
        final b = local[key];
        if (hasServer && hasLocal && a is Map && b is Map) {
          compare(Map<String, dynamic>.from(a), Map<String, dynamic>.from(b), name);
        } else if (hasServer != hasLocal || jsonEncode(a) != jsonEncode(b)) {
          differences.add((name, hasServer, a, hasLocal, b));
        }
      }
    }
    if (conflict != null) compare(conflict.serverPreferences, conflict.localPreferences, '');
    String label(String key) => switch (key) {
      'diet' || 'dietary_preference' => l10n.safetySyncDiet,
      'allergies' => l10n.safetySyncAllergies,
      'health_conditions' => l10n.safetySyncConditions,
      'household_size' => l10n.safetySyncHousehold,
      'disliked_ingredients' => l10n.safetySyncDisliked,
      _ => key,
    };
    String display(String key, bool present, dynamic value) {
      if (!present) return l10n.safetySyncMissing;
      if (value == null) return l10n.safetySyncNull;
      String choice(dynamic item) {
        if (item is! String) return jsonEncode(item);
        if (key == 'diet' || key == 'dietary_preference') {
          for (final diet in DietaryPreference.values) {
            if (diet.wire == item) return diet.label(l10n);
          }
        }
        if (key == 'allergies') return AllergyGroup.fromWire(item)?.label(l10n) ?? item;
        if (key == 'health_conditions') return HealthCondition.fromWire(item)?.label(l10n) ?? item;
        return item;
      }
      return value is List ? value.map(choice).join(', ') : choice(value);
    }
    Future<void> run(Future<void> Function() action) async {
      if (_busy) return;
      setState(() { _busy = true; _error = false; });
      try {
        await action();
      } catch (_) {
        if (mounted) setState(() => _error = true);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    void choose(bool server) {
      final current = ref.read(safetySyncControllerProvider);
      final notifier = ref.read(safetySyncControllerProvider.notifier);
      if (current.isLoading || current.hasError || current.asData?.value != SafetySyncStatus.conflict ||
          !identical(notifier.conflict, conflict)) return;
      run(server ? notifier.useServer : notifier.keepLocal);
    }
    final reviewing = conflict != null && identical(_reviewed, conflict);
    return Material(
      color: Theme.of(context).colorScheme.errorContainer,
      child: SafeArea(
        bottom: false,
        child: Semantics(
          liveRegion: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .55),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Gap.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(status == SafetySyncStatus.conflict ? l10n.safetySyncConflict : status == null && !sync.hasError ? l10n.safetySyncLoading : l10n.safetySyncPending),
                  if (_error) Text(l10n.safetySyncError),
                  Wrap(children: [
                    if (!sync.isLoading)
                      TextButton(
                        onPressed: _busy ? null : () => run(ref.read(safetySyncControllerProvider.notifier).retry),
                        child: Text(l10n.safetySyncRetry),
                      ),
                    if (status == SafetySyncStatus.pending)
                      TextButton(
                        onPressed: _busy ? null : () => run(ref.read(safetySyncControllerProvider.notifier).useServer),
                        child: Text(l10n.safetySyncDiscardPending),
                      ),
                    if (conflict != null)
                      TextButton(
                        onPressed: () => setState(() => _reviewed = reviewing ? null : conflict),
                        child: Text(reviewing ? l10n.safetySyncClose : l10n.safetySyncReview),
                      ),
                  ]),
                  if (reviewing && conflict != null) ...[
                    Text(l10n.safetySyncUnpatchedNotice),
                    for (final (key, hasServer, server, hasLocal, local) in differences)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(label(key), style: Theme.of(context).textTheme.titleSmall),
                          Text('${l10n.safetySyncServer}: ${display(key, hasServer, server)}'),
                          Text('${l10n.safetySyncDevice}: ${display(key, hasLocal, local)}'),
                        ]),
                      ),
                    Wrap(children: [
                      TextButton(onPressed: _busy ? null : () => choose(true), child: Text(l10n.safetySyncUseServer)),
                      TextButton(onPressed: _busy ? null : () => choose(false), child: Text(l10n.safetySyncKeepDevice)),
                    ]),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
