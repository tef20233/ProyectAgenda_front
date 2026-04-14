import 'package:flutter/material.dart';

class ResponsiveLayoutData {
  const ResponsiveLayoutData._({
    required this.width,
    required this.contentMaxWidth,
    required this.pagePadding,
    required this.compactCardImageHeight,
    required this.regularCardImageHeight,
  });

  factory ResponsiveLayoutData.fromWidth(double width) {
    final contentMaxWidth = switch (width) {
      >= 1280 => 1180.0,
      >= 1024 => 1040.0,
      >= 720 => 920.0,
      _ => double.infinity,
    };

    final pagePadding = switch (width) {
      < 360 => 12.0,
      < 720 => 16.0,
      < 1024 => 20.0,
      _ => 24.0,
    };

    return ResponsiveLayoutData._(
      width: width,
      contentMaxWidth: contentMaxWidth,
      pagePadding: pagePadding,
      compactCardImageHeight: width < 360 ? 124 : 138,
      regularCardImageHeight: width < 360 ? 150 : 164,
    );
  }

  final double width;
  final double contentMaxWidth;
  final double pagePadding;
  final double compactCardImageHeight;
  final double regularCardImageHeight;

  bool get isCompactPhone => width < 360;
  bool get isPhone => width < 720;
  bool get shouldStackFormFields => width < 520;
  bool get shouldStackToolbar => width < 440;
}

typedef ResponsivePageBuilder =
    Widget Function(BuildContext context, ResponsiveLayoutData layout);

class ResponsivePageBody extends StatelessWidget {
  const ResponsivePageBody({
    super.key,
    required this.builder,
  });

  final ResponsivePageBuilder builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = ResponsiveLayoutData.fromWidth(constraints.maxWidth);
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: layout.contentMaxWidth),
            child: builder(context, layout),
          ),
        );
      },
    );
  }
}
