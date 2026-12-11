import 'package:flutter/material.dart';
import '../learning/activity_factory.dart';

/// Ensures at most one modal bottom sheet is visible at a time across the Kids app,
/// preventing stacked/overlapping sheets when AI voice, quiz, or user taps collide.
class KidsSheetCoordinator {
  KidsSheetCoordinator._();
  static final KidsSheetCoordinator instance = KidsSheetCoordinator._();

  bool _isOpen = false;
  String? _activeSheetId;
  BuildContext? _activeContext;

  bool get isSheetOpen => _isOpen;
  String? get activeSheetId => _activeSheetId;

  /// Close any currently active sheet before opening a new one.
  void closeActiveSheet() {
    if (_isOpen && _activeContext != null) {
      final ctx = _activeContext!;
      if (ctx.mounted && Navigator.of(ctx, rootNavigator: true).canPop()) {
        Navigator.of(ctx, rootNavigator: true).pop();
      }
    }
    _isOpen = false;
    _activeSheetId = null;
    _activeContext = null;
  }

  /// Show a modal bottom sheet exclusively, popping any existing open sheet first.
  Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    String? sheetId,
    bool isScrollControlled = true,
    Color backgroundColor = Colors.transparent,
    Color? barrierColor,
    bool useRootNavigator = false,
  }) async {
    if (_isOpen) {
      closeActiveSheet();
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    if (!context.mounted) return null;

    _isOpen = true;
    _activeSheetId = sheetId;
    _activeContext = context;

    try {
      return await showModalBottomSheet<T>(
        context: context,
        isScrollControlled: isScrollControlled,
        backgroundColor: backgroundColor,
        barrierColor: barrierColor,
        useRootNavigator: useRootNavigator,
        builder: builder,
      );
    } finally {
      if (_activeSheetId == sheetId) {
        _isOpen = false;
        _activeSheetId = null;
        _activeContext = null;
      }
    }
  }

  /// Route any activity directly to the modular zero-scroll ActivityFactory sheets
  /// instead of the legacy DynamicInteractiveBottomSheet monolith.
  Future<T?> showActivity<T>({
    required BuildContext context,
    required String activityType,
    required String title,
    required Map<String, dynamic> payload,
  }) {
    return show<T>(
      context: context,
      sheetId: 'activity_$activityType',
      builder: (ctx) => ActivityFactory.build(
        activityType: activityType,
        title: title,
        payload: payload,
        onClose: () => Navigator.of(ctx).pop(),
      ),
    );
  }
}
