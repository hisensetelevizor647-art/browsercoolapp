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

  double get horizontalPadding => isPhone ? 16.0 : (isRound ? 22.0 : 10.0);
  double get topPadding => isPhone ? 10.0 : (isRound ? 24.0 : 8.0);
  double get bottomPadding => isPhone ? 12.0 : (isRound ? 18.0 : 8.0);
}
