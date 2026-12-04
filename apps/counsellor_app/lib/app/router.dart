import 'package:flutter/material.dart';

/// Route registry placeholder for the counsellor application.
///
/// Register feature routes here once the navigation library and Figma screen
/// flows are approved for implementation.
abstract final class CounsellorRouter {
  static const String initial = '/';

  static Map<String, WidgetBuilder> buildRoutes({
    required WidgetBuilder homeBuilder,
  }) {
    return <String, WidgetBuilder>{
      initial: homeBuilder,
    };
  }
}
