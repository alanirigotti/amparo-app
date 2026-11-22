import 'package:flutter/material.dart';

/// AMPARO shield rendered with the application's theme colors.
/// The fitting box keeps the mark inside narrow parent constraints.
class AppLogo extends StatelessWidget {
  const AppLogo({this.size = 72, super.key}) : assert(size > 0);
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: FittedBox(
      fit: BoxFit.contain,
      child: Icon(
        Icons.shield_outlined,
        size: size,
        color: Theme.of(context).colorScheme.primary,
        semanticLabel: 'Logo do AMPARO',
      ),
    ),
  );
}
