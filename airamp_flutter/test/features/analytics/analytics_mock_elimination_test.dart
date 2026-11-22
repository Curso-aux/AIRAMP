import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Production Analytics Mock Elimination Suite', () {
    const superAdminOverviewPath =
        'lib/src/features/super_admin/presentation/tabs/super_admin_overview_tab.dart';
    const campusAdminWebAnalyticsPath =
        'lib/src/features/admin/presentation/web/admin_web_analytics_view.dart';
    const teacherDashboardPath =
        'lib/src/features/teacher/presentation/teacher_dashboard_screen.dart';
    const studentFourTierWidgetPath =
        'lib/src/features/student/presentation/components/student_four_tier_analytics_widget.dart';
    const studentAnalyticsSheetPath =
        'lib/src/features/student/presentation/components/student_analytics_sheet.dart';

    final productionRoleScreens = [
      superAdminOverviewPath,
      campusAdminWebAnalyticsPath,
      teacherDashboardPath,
      studentFourTierWidgetPath,
      studentAnalyticsSheetPath,
    ];

    // ─────────────────────────────────────────────────────────
    // 1. Super-Admin Mock Elimination
    // ─────────────────────────────────────────────────────────
    group('1. Super-Admin Production View Mock Elimination', () {
      test('super_admin_overview_tab does not watch superAdminDemoAnalyticsProvider', () {
        final file = File(superAdminOverviewPath);
        expect(file.existsSync(), isTrue, reason: 'Super Admin Overview tab must exist');

        final content = file.readAsStringSync();
        expect(
          content.contains('superAdminDemoAnalyticsProvider'),
          isFalse,
          reason:
              'Super Admin overview must not watch superAdminDemoAnalyticsProvider; must consume live database/repository data',
        );
      });

      test('super_admin_overview_tab does not render AnalyticsDemoControlBar', () {
        final file = File(superAdminOverviewPath);
        final content = file.readAsStringSync();
        expect(
          content.contains('AnalyticsDemoControlBar'),
          isFalse,
          reason: 'Production Super Admin view must not render AnalyticsDemoControlBar',
        );
      });
    });

    // ─────────────────────────────────────────────────────────
    // 2. Campus-Admin Mock Elimination
    // ─────────────────────────────────────────────────────────
    group('2. Campus-Admin Production View Mock Elimination', () {
      test('admin_web_analytics_view does not watch campusAdminDemoAnalyticsProvider', () {
        final file = File(campusAdminWebAnalyticsPath);
        expect(file.existsSync(), isTrue, reason: 'Campus Admin Web Analytics view must exist');

        final content = file.readAsStringSync();
        expect(
          content.contains('campusAdminDemoAnalyticsProvider'),
          isFalse,
          reason:
              'Campus Admin view must not watch campusAdminDemoAnalyticsProvider; must consume live database/repository data',
        );
      });

      test('admin_web_analytics_view does not render AnalyticsDemoControlBar', () {
        final file = File(campusAdminWebAnalyticsPath);
        final content = file.readAsStringSync();
        expect(
          content.contains('AnalyticsDemoControlBar'),
          isFalse,
          reason: 'Production Campus Admin view must not render AnalyticsDemoControlBar',
        );
      });
    });

    // ─────────────────────────────────────────────────────────
    // 3. Teacher Mock Elimination
    // ─────────────────────────────────────────────────────────
    group('3. Teacher Production View Mock Elimination', () {
      test('teacher_dashboard_screen does not watch teacherDemoAnalyticsProvider', () {
        final file = File(teacherDashboardPath);
        expect(file.existsSync(), isTrue, reason: 'Teacher Dashboard screen must exist');

        final content = file.readAsStringSync();
        expect(
          content.contains('teacherDemoAnalyticsProvider'),
          isFalse,
          reason:
              'Teacher dashboard must not watch teacherDemoAnalyticsProvider; must consume live database stats',
        );
      });

      test('teacher_dashboard_screen does not render AnalyticsDemoControlBar', () {
        final file = File(teacherDashboardPath);
        final content = file.readAsStringSync();
        expect(
          content.contains('AnalyticsDemoControlBar'),
          isFalse,
          reason: 'Production Teacher dashboard must not render AnalyticsDemoControlBar',
        );
      });
    });

    // ─────────────────────────────────────────────────────────
    // 4. Student Mock Elimination
    // ─────────────────────────────────────────────────────────
    group('4. Student Production View Mock Elimination', () {
      test('student_four_tier_analytics_widget does not watch studentDemoAnalyticsProvider', () {
        final file = File(studentFourTierWidgetPath);
        expect(file.existsSync(), isTrue, reason: 'Student Four-Tier widget must exist');

        final content = file.readAsStringSync();
        expect(
          content.contains('studentDemoAnalyticsProvider'),
          isFalse,
          reason:
              'Student Four-Tier widget must not watch studentDemoAnalyticsProvider; must consume live student repository stats',
        );
      });

      test('student_four_tier_analytics_widget does not render AnalyticsDemoControlBar', () {
        final file = File(studentFourTierWidgetPath);
        final content = file.readAsStringSync();
        expect(
          content.contains('AnalyticsDemoControlBar'),
          isFalse,
          reason: 'Production Student Four-Tier widget must not render AnalyticsDemoControlBar',
        );
      });

      test('student_analytics_sheet does not watch studentDemoAnalyticsProvider', () {
        final file = File(studentAnalyticsSheetPath);
        expect(file.existsSync(), isTrue, reason: 'Student Analytics Sheet must exist');

        final content = file.readAsStringSync();
        expect(
          content.contains('studentDemoAnalyticsProvider'),
          isFalse,
          reason:
              'Student Analytics Sheet must not watch studentDemoAnalyticsProvider; must consume live student stats',
        );
      });

      test('student_analytics_sheet does not render AnalyticsDemoControlBar', () {
        final file = File(studentAnalyticsSheetPath);
        final content = file.readAsStringSync();
        expect(
          content.contains('AnalyticsDemoControlBar'),
          isFalse,
          reason: 'Production Student Analytics Sheet must not render AnalyticsDemoControlBar',
        );
      });
    });

    // ─────────────────────────────────────────────────────────
    // 5. Global Production Architecture Cleanliness
    // ─────────────────────────────────────────────────────────
    group('5. Production Screens Import & Architecture Integrity', () {
      test('Production role views do not import analytics_demo_control_bar.dart', () {
        for (final path in productionRoleScreens) {
          final file = File(path);
          if (!file.existsSync()) continue;

          final content = file.readAsStringSync();
          expect(
            content.contains('analytics_demo_control_bar.dart'),
            isFalse,
            reason: 'Production file $path must not import analytics_demo_control_bar.dart',
          );
        }
      });

      test('Production role views do not import analytics_demo_engine.dart directly', () {
        for (final path in productionRoleScreens) {
          final file = File(path);
          if (!file.existsSync()) continue;

          final content = file.readAsStringSync();
          expect(
            content.contains('analytics_demo_engine.dart'),
            isFalse,
            reason: 'Production file $path must not import analytics_demo_engine.dart',
          );
        }
      });
    });
  });
}
