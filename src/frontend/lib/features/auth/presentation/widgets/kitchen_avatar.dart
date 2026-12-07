import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';

/// Displays the current account's avatar, never a remote URL.
class KitchenAvatar extends ConsumerWidget {
  const KitchenAvatar({required this.name, required this.size, super.key});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final encoded = ref.watch(sessionControllerProvider.select(
      (session) => session.asData?.value?.user.avatarJpegBase64,
    ));
    Uint8List? bytes;
    if (encoded != null && encoded.length <= 699052) {
      try {
        bytes = base64Decode(encoded);
      } on FormatException {
        bytes = null;
      }
    }
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
      foregroundImage: bytes == null ? null : MemoryImage(bytes),
      onForegroundImageError: bytes == null ? null : (_, __) {},
      child: Text(initial),
    );
  }
}
