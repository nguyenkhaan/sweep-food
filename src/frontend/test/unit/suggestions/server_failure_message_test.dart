import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

void main() {
  test('server failures use a localized message instead of raw server text', () async {
    final l10n = await AppL10n.delegate.load(const Locale('vi'));
    const failure = ServerFailure(message: 'Internal server error.');
    expect(failure.localizedMessage(l10n), l10n.failUnknown);
  });
}
