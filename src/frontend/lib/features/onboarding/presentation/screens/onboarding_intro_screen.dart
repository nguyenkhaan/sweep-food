import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_logo.dart';
import 'package:sweepfood/core/widgets/app_text_button.dart';
import 'package:sweepfood/core/widgets/primary_button.dart';

/// Introduces food-profile setup after the account's first sign-in.
class OnboardingIntroScreen extends StatelessWidget {
  const OnboardingIntroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Row(
                children: [
                  const ExcludeSemantics(child: AppLogo(size: Gap.xxxl)),
                  Gap.gapSm,
                  Flexible(
                    child: Text(
                      AppConstants.appName,
                      style: context.text.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(Gap.lg),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const ExcludeSemantics(
                            child: SizedBox(
                              height: Gap.xxxl * 5,
                              child: _WelcomeBowl(),
                            ),
                          ),
                          Gap.gapXl,
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.onbFoodProfileTitle,
                              style: context.text.headlineLarge,
                            ),
                          ),
                          Gap.gapSm,
                          Text(
                            l10n.onbFoodProfileBody,
                            style: context.text.bodyLarge?.copyWith(
                              color: context.sweep.textSecondary,
                            ),
                          ),
                          Gap.gapMd,
                          Text(
                            l10n.onbFoodProfileEditHint,
                            style: context.text.bodySmall?.copyWith(
                              color: context.sweep.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.surface,
          border: Border(top: BorderSide(color: context.sweep.hairline)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(
                label: l10n.foodSetupStart,
                onPressed: () => context.go(Routes.onboardingDiet),
              ),
              Gap.gapXs,
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: kMinInteractiveDimension,
                ),
                child: AppTextButton(
                  label: l10n.onbLater,
                  onPressed: () => context.go(Routes.onboardingPantry),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeBowl extends StatefulWidget {
  const _WelcomeBowl();

  @override
  State<_WelcomeBowl> createState() => _WelcomeBowlState();
}

class _WelcomeBowlState extends State<_WelcomeBowl>
    with SingleTickerProviderStateMixin {
  late final _steam = AnimationController(
    vsync: this,
    duration: AppMotion.onboardingSteamCycle,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _steam.stop();
    } else if (!_steam.isAnimating) {
      _steam.repeat(count: 3);
    }
  }

  @override
  void dispose() {
    _steam.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    // All layers use the illustration's original 220 × 180 coordinate system.
    return FittedBox(
      child: SizedBox(
        width: 220,
        height: 180,
        child: AnimatedBuilder(
          animation: _steam,
          child: SvgPicture.asset('assets/illustrations/welcome_recipes.svg'),
          builder: (context, bowl) {
            final waves = [
              for (var i = 0; i < 3; i++)
                .5 + .5 * math.sin((_steam.value - i * .18) * math.pi * 2),
            ];
            return Stack(
              fit: StackFit.expand,
              children: [
                bowl!,
                SvgPicture.asset(
                  'assets/illustrations/welcome_ingredients.svg',
                ),
                for (var i = 0; i < 3; i++)
                  Positioned(
                    left: 84.0 + 22 * i,
                    top: (i == 1 ? 25.0 : 30.0) - (reduced ? 0 : 9 * waves[i]),
                    width: 8,
                    height: 24,
                    child: Opacity(
                      opacity: reduced ? 1 : .35 + .65 * waves[i],
                      child: SvgPicture.asset(
                        'assets/illustrations/welcome_steam.svg',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
