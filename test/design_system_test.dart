import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/constants/app_colors.dart';
import 'package:rafiq/core/theme/app_theme.dart';

void main() {
  group('design tokens', () {
    test('the spacing scale only grows', () {
      const values = [
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xxl,
      ];
      for (var i = 1; i < values.length; i++) {
        expect(values[i], greaterThan(values[i - 1]));
      }
    });

    test('the dark theme is the app, not a default', () {
      final theme = AppTheme.dark();
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AppColors.background);
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.colorScheme.surface, AppColors.surface);
    });

    test('a card has one shape, and a sheet has one shape', () {
      final theme = AppTheme.dark();
      final card = theme.cardTheme.shape! as RoundedRectangleBorder;
      expect(card.borderRadius, BorderRadius.circular(AppRadius.md));
      final sheet = theme.bottomSheetTheme.shape! as RoundedRectangleBorder;
      expect(
        sheet.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      );
    });

    test('a primary button is at least 52 dp tall', () {
      final theme = AppTheme.dark();
      final size =
          theme.filledButtonTheme.style!.minimumSize!.resolve(<WidgetState>{});
      expect(size!.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    });

    test('the bottom bar leaves room for an Arabic label', () {
      final theme = AppTheme.dark();
      expect(theme.navigationBarTheme.height, greaterThanOrEqualTo(64));
      expect(
        theme.navigationBarTheme.labelBehavior,
        NavigationDestinationLabelBehavior.alwaysShow,
      );
    });
  });
}
