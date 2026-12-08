import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/screen_header.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';

/// The information screen: where the food data comes from. Open Food Facts is published under the Open
/// Database License, which requires this attribution to be visible in the app (analysis, risk "ODbL").
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            ScreenHeader(title: l10n.aboutTitle),
            const SizedBox(height: 16),
            Text(
              l10n.aboutOffAttribution,
              style: nunito(15, AppWeights.regular, color: palette.ink),
            ),
          ],
        ),
      ),
    );
  }
}
