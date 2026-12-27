import 'package:flutter/material.dart';

class DeviceLayout {
  const DeviceLayout({
    required this.isPhone,
    required this.isWatch,
    required this.isRound,
    required this.width,
    required this.height,
  });

  final bool isPhone;
  final bool isWatch;
  final bool isRound;
  final double width;
  final double height;

  factory DeviceLayout.of(BuildContext context, {bool isRoundWatch = false}) {
    final size = MediaQuery.sizeOf(context);
    final isPhone = size.shortestSide >= 360 && !isRoundWatch;
    final isWatch = !isPhone;
    final isRound = isRoundWatch && isWatch;
    return DeviceLayout(
      isPhone: isPhone,
      isWatch: isWatch,
      isRound: isRound,
      width: size.width,
      height: size.height,
    );
  }

  /// Wear OS percentage-based outer horizontal margin so content clears curved bezels.
  double get horizontalPadding =>
      isPhone ? 16.0 : (isRound ? width * 0.085 : width * 0.05);

  /// Safe top inset inside the upper circular arc of a round watch.
  double get topArcPadding =>
      isPhone ? 10.0 : (isRound ? height * 0.065 : 8.0);

  /// Safe bottom inset inside the lower circular arc of a round watch.
  double get bottomArcPadding =>
      isPhone ? 12.0 : (isRound ? height * 0.07 : 8.0);

  /// Generous top padding for scrollable watch lists so first item clears the bezel.
  double get listTopPadding =>
      isPhone ? 10.0 : (isRound ? height * 0.14 : 10.0);

  /// Generous bottom padding for scrollable watch lists so last item clears the bezel.
  double get listBottomPadding =>
      isPhone ? 16.0 : (isRound ? height * 0.16 : 12.0);
}
