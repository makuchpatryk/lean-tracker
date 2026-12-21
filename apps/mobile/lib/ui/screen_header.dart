import 'package:flutter/material.dart';

import 'theme.dart';
import 'tokens.dart';

/// Back arrow and a title, the top of the inner screens of the Diary and the products flow.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({required this.title, this.trailing, super.key});

  final String title;

  /// An action at the end of the header, such as an add button.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        // Pops the route: the screens are pushed above the Diary (go_router child routes).
        BackButton(color: palette.ink),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: nunito(22, AppWeights.semiBold, color: palette.ink),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}
