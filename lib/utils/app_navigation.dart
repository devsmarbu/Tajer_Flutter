import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Safe navigation helpers that bypass GetX's `Get.back()` snackbar interception
/// (which can block popup dismissal or throw `LateInitializationError` in
/// `SnackbarController._controller`).
class AppNavigation {
  AppNavigation._();

  /// Safely pops the nearest (or root) [Navigator] route.
  ///
  /// Pass [context] whenever available (e.g., from a dialog/bottom sheet
  /// builder or widget `build` method) so the exact owning Navigator is popped.
  /// Falls back to [Get.key.currentState] when [context] is omitted.
  static void safeBack<T>({
    T? result,
    BuildContext? context,
    bool rootNavigator = false,
  }) {
    if (context != null) {
      final navigator = Navigator.of(context, rootNavigator: rootNavigator);
      if (navigator.canPop()) {
        navigator.pop<T>(result);
      }
      return;
    }

    final navState = Get.key.currentState;
    if (navState != null && navState.canPop()) {
      navState.pop<T>(result);
    }
  }
}
