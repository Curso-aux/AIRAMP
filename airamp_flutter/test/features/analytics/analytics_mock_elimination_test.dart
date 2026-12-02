import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:airamp_flutter/src/core/database/database_helper.dart';
import 'package:airamp_flutter/src/features/admin/data/admin_repository.dart';
import 'package:airamp_flutter/src/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:airamp_flutter/src/features/admin/presentation/web/admin_web_analytics_view.dart';
import 'package:airamp_flutter/src/features/auth/application/auth_provider.dart';
import 'package:airamp_flutter/src/features/student/data/student_repository.dart';
import 'package:airamp_flutter/src/features/student/presentation/components/student_analytics_sheet.dart';
import 'package:airamp_flutter/src/features/student/presentation/components/student_four_tier_analytics_widget.dart';
import 'package:airamp_flutter/src/features/submissions/data/submissions_repository.dart';
import 'package:airamp_flutter/src/features/super_admin/data/super_admin_repository.dart';
import 'package:airamp_flutter/src/features/super_admin/presentation/tabs/super_admin_overview_tab.dart';
import 'package:airamp_flutter/src/features/teacher/data/teacher_repository.dart';
import 'package:airamp_flutter/src/features/teacher/data/teacher_schedule_repository.dart';
import 'package:airamp_flutter/src/features/teacher/presentation/teacher_dashboard_screen.dart';

class _TestAuthNotifier extends AuthNotifier {
  final User? initialUser;
  _TestAuthNotifier([this.initialUser]);

  @override
  User? build() => initialUser;

  void switchUser(User? user) {
    state = user;
  }
}

class _ZeroSchoolsNotifier extends SchoolsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];
}

class _ZeroSchoolAdminsNotifier extends SchoolAdminsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];
}

class _ZeroSubjectsNotifier extends SubjectsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];
}

class _ZeroSectionsNotifier extends SectionsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];
}

class _ZeroAnnouncementsNotifier extends AnnouncementsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];
}

class _ZeroAdminAnalyticsNotifier extends AdminAnalyticsNotifier {
  @override
  Map<String, dynamic> build() => const {
    'totalUsers': 0,
    'totalStudents': 0,
    'totalTeachers': 0,
    'totalAdmins': 0,
    'totalEnrollments': 0,
    'totalSubjects': 0,
    'totalTopics': 0,
    'totalLos': 0,
    'totalSections': 0,
    'totalAttempts': 0,
    'passedAttempts': 0,
    'passRate': 0,
    'avgScore': 0,
    'unassignedStudents': 0,
    'demographics': <String, dynamic>{},
    'subjectEnrollments': <Map<String, dynamic>>[],
    'sectionDistribution': <Map<String, dynamic>>[],
    'monthlyAttempts': <Map<String, dynamic>>[],
    'gradeDistribution': <Map<String, dynamic>>[],
    'recentAnnouncements': <Map<String, dynamic>>[],
    'recentAttempts': <Map<String, dynamic>>[],
    'studentTeacherRatio': '0',
    'hasData': false,
  };

  @override
  Future<void> loadAnalytics({AnalyticsFilter? filter, bool syncCloud = false}) async {}
}

class _ZeroStudentCoursesNotifier extends StudentCoursesNotifier {
  @override
  List<Map<String, dynamic>> build() => const [
    {
      'id': 1,
      'subject_code': 'MATH-10',
      'name': 'Mathematics 10',
      'completed_los': 0,
      'total_los': 4,
    },
  ];
}

class _ZeroStudentProgressNotifier extends StudentProgressNotifier {
  @override
  Map<String, dynamic> build() => const {
    'activeCourses': 1,
    'completed': 0,
    'total': 4,
    'pending': 4,
    'average': 0.0,
    'best': 0.0,
    'totalAttempts': 0,
    'passedAttempts': 0,
  };

  @override
  Future<void> loadProgress({int? subjectId}) async {}
}

class _ZeroStudentQuizAssignmentsNotifier extends StudentQuizAssignmentsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];

  @override
  Future<void> loadAssignedQuizzes({int? subjectId}) async {}
}

class _ZeroStudentFourTierNotifier extends StudentFourTierAnalyticsNotifier {
  @override
  Map<String, dynamic> build() => const {
    'activeCourses': 1,
    'totalLos': 4,
    'completedLos': 0,
    'loCompletionRate': 0,
    'totalAttempts': 0,
    'passedAttempts': 0,
    'passRate': 0,
    'avgScore': 0,
    'totalSubmissions': 0,
    'onTimeSubmissions': 0,
    'lateSubmissions': 0,
    'avgSubmissionScore': 0,
    'subjectAttainments': <Map<String, dynamic>>[
      {
        'id': 1,
        'name': 'Mathematics 10',
        'code': 'MATH-10',
        'avgScore': 0,
        'attemptsCount': 0,
        'totalLos': 4,
        'completedLos': 0,
      },
    ],
    'weakestSubject': null,
    'strongestSubject': null,
    'bloomsProfile': <Map<String, dynamic>>[
      {'label': 'Recalling Facts', 'value': 0.0},
      {'label': 'Understanding Lessons', 'value': 0.0},
      {'label': 'Solving Problems', 'value': 0.0},
      {'label': 'Connecting Ideas', 'value': 0.0},
      {'label': 'Checking & Judging', 'value': 0.0},
      {'label': 'Creative Projects', 'value': 0.0},
    ],
    'rapidAttemptCount': 0,
    'projectedScore': 0,
    'gradeLetter': 'N/A',
    'riskLevel': 'No Data',
    'trajectoryPoints': <Map<String, dynamic>>[],
    'recommendations': <Map<String, dynamic>>[],
  };

  @override
  Future<void> loadAnalytics([String? studentId, String? section]) async {}
}

class _ZeroTeacherDashboardNotifier extends TeacherDashboardNotifier {
  @override
  Map<String, dynamic> build() => const {
    'totalSubjects': 0,
    'totalStudents': 0,
    'totalAttempts': 0,
    'passedAttempts': 0,
    'passRate': 0,
    'avgScore': 0,
    'masteryCount': 0,
    'proficientCount': 0,
    'needsAttentionCount': 0,
    'forecastPassRate': 0,
    'atRiskStudents': <Map<String, dynamic>>[],
    'recommendedActions': <Map<String, dynamic>>[],
    'classAssessmentTrajectory': <Map<String, dynamic>>[],
    'topicMastery': <Map<String, dynamic>>[],
    'recentAttempts': <Map<String, dynamic>>[],
    'turnInRate': 0,
    'turnInSubmitted': 0,
    'turnInTotal': 0,
    'turnInPending': 0,
  };

  @override
  Future<void> reload({String? section, String? studentId, bool resetFilters = false}) async {}
}

class _ZeroTeacherSubjectsNotifier extends TeacherSubjectsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];

  @override
  Future<void> reload() async {}
}

class _ZeroTeacherStudentsNotifier extends TeacherStudentsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];

  @override
  Future<void> reload({String? section, String? query}) async {}
}

class _ZeroTeacherAnnouncementsNotifier extends TeacherAnnouncementsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [];

  @override
  Future<void> reload({String? sectionFilter}) async {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Production Analytics Mock Elimination Suite', () {
    const superAdminOverviewPath =
        'lib/src/features/super_admin/presentation/tabs/super_admin_overview_tab.dart';
    const campusAdminWebAnalyticsPath =
        'lib/src/features/admin/presentation/web/admin_web_analytics_view.dart';
    const campusAdminDashboardPath =
        'lib/src/features/admin/presentation/admin_dashboard_screen.dart';
    const teacherDashboardPath =
        'lib/src/features/teacher/presentation/teacher_dashboard_screen.dart';
    const studentFourTierWidgetPath =
        'lib/src/features/student/presentation/components/student_four_tier_analytics_widget.dart';
    const studentAnalyticsSheetPath =
        'lib/src/features/student/presentation/components/student_analytics_sheet.dart';

    final productionRoleScreens = [
      superAdminOverviewPath,
      campusAdminWebAnalyticsPath,
      campusAdminDashboardPath,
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

      test('admin_dashboard_screen does not watch campusAdminDemoAnalyticsProvider', () {
        final file = File(campusAdminDashboardPath);
        expect(file.existsSync(), isTrue, reason: 'Campus Admin dashboard screen must exist');

        final content = file.readAsStringSync();
        expect(content.contains('campusAdminDemoAnalyticsProvider'), isFalse);
        expect(content.contains('AnalyticsDemoControlBar'), isFalse);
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
          expect(file.existsSync(), isTrue, reason: '$path must exist');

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
          expect(file.existsSync(), isTrue, reason: '$path must exist');

          final content = file.readAsStringSync();
          expect(
            content.contains('analytics_demo_engine.dart'),
            isFalse,
            reason: 'Production file $path must not import analytics_demo_engine.dart',
          );
        }
      });
    });

    // ─────────────────────────────────────────────────────────
    // 6. Static Inline Fallback & Raw Color Elimination
    // ─────────────────────────────────────────────────────────
    group('6. Static Inline Fallback & Raw Color Elimination', () {
      test('student_analytics_sheet eliminates hardcoded fallbacks, wrong keys, and Colors.orange', () {
        final content = File(studentAnalyticsSheetPath).readAsStringSync();
        final forbiddenPatterns = <RegExp>[
          RegExp(r"TrendPoint\(label:\s*'W[12]'"),
          RegExp(r'outerValue:\s*completionPct\.toDouble\(\)\s*>\s*0\s*\?\s*completionPct\.toDouble\(\)\s*:\s*75\.0'),
          RegExp(r'\?\?\s*75\.0'),
          RegExp(r':\s*40\.0'),
          RegExp(r':\s*78\.0'),
          RegExp(r'return\s+74;'),
          RegExp(r'return\s+82;'),
          RegExp(r'return\s+88;'),
          RegExp(r'"92%"'),
          RegExp(r'"68%"'),
          RegExp(r'"84%"'),
          RegExp(r'Colors\.orange'),
          RegExp(r"progress\['avgScore'\]"),
          RegExp(r'~1\.2 lessons / week'),
        ];
        for (final pattern in forbiddenPatterns) {
          expect(
            pattern.hasMatch(content),
            isFalse,
            reason: 'student_analytics_sheet must not contain forbidden pattern: ${pattern.pattern}',
          );
        }
      });

      test('admin_dashboard_screen eliminates zero-state 80/100 fallbacks and mock name', () {
        final content = File(campusAdminDashboardPath).readAsStringSync();
        expect(RegExp(r'\?\s*passRate\s*\+\s*3\s*:\s*80').hasMatch(content), isFalse);
        expect(RegExp(r'regular\s*/\s*totalStudents\s*\*\s*100\)\s*:\s*100').hasMatch(content), isFalse);
        expect(RegExp(r'assignedStudents\s*/\s*totalStudents\)\s*\*\s*100\)\.round\(\)\s*:\s*100').hasMatch(content), isFalse);
        expect(content.contains('Teacher John Reyes'), isFalse);
      });

      test('admin_web_analytics_view eliminates mock fallbacks and Colors.red', () {
        final content = File(campusAdminWebAnalyticsPath).readAsStringSync();
        expect(RegExp(r'Colors\.red').hasMatch(content), isFalse);
        expect(content.contains('progress: 0.85'), isFalse);
        expect(RegExp(r'sectionDistribution\.length\s*:\s*6').hasMatch(content), isFalse);
        expect(RegExp(r'regular\s*/\s*totalStudents\s*\*\s*100\)\s*:\s*100').hasMatch(content), isFalse);
        expect(RegExp(r'assignedStudents\s*/\s*totalStudents\)\s*\*\s*100\)\.round\(\)\s*:\s*100').hasMatch(content), isFalse);
      });

      test('teacher_dashboard_screen eliminates inline mocks, hardcoded trends, and raw hexes', () {
        final content = File(teacherDashboardPath).readAsStringSync();
        final forbidden = [
          'std_mock',
          'Grade 12 - Sapphire',
          'Quiz 3',
          'UI Architecture',
          'local storage',
          '+3.8% vs last mod',
          '+4.2% mastery',
          '+1 this term',
          '+4 this term',
          '-1.5% vs target',
          '0xFFEF4444',
          '0xFFDC2626',
          '0xFF059669',
          '0xFF0284C7',
        ];
        for (final token in forbidden) {
          expect(
            content.contains(token),
            isFalse,
            reason: 'teacher_dashboard_screen must not contain forbidden token: $token',
          );
        }
      });

      test('super_admin_overview_tab eliminates synthetic sparklines, 1.0 donut floors, and dev email', () {
        final content = File(superAdminOverviewPath).readAsStringSync();
        final forbidden = [
          'evangelistachristian88@gmail.com',
          '[1.0, 1.0, 1.0',
          '[2.0, 3.0, 4.0',
          '[1.0, 2.0, 2.0',
          '[2.0, 4.0, 5.0',
        ];
        for (final token in forbidden) {
          expect(
            content.contains(token),
            isFalse,
            reason: 'super_admin_overview_tab must not contain forbidden token: $token',
          );
        }
        expect(RegExp(r'totalStudents\.toDouble\(\)\s*>\s*0\s*\?\s*totalStudents\.toDouble\(\)\s*:\s*1\.0').hasMatch(content), isFalse);
        expect(RegExp(r'staffingHealth\s*=.*\?\s*.*\s*:\s*100\.0', dotAll: true).hasMatch(content), isFalse);
      });
    });

    // ─────────────────────────────────────────────────────────
    // 7. Zero-State Widget Rendering & Multi-Viewport Overflow Regression
    // ─────────────────────────────────────────────────────────
    group('7. Zero-State Widget Rendering & Multi-Viewport Overflow Regression', () {
      testWidgets('SuperAdminOverviewTab renders zero-state cleanly across 1440x900, 1280x900, and 375x812', (tester) async {
        final zeroStats = <String, dynamic>{
          'total_schools': 0,
          'total_admins': 0,
          'school_admins': 0,
          'super_admins': 0,
          'total_teachers': 0,
          'total_students': 0,
          'total_sections': 0,
          'total_subjects': 0,
          'total_attempts': 0,
          'overall_pass_rate': 0,
          'average_score': 0,
          'student_teacher_ratio': '0:0',
        };

        for (final size in const [Size(1440, 900), Size(1280, 900), Size(375, 812)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authProvider.overrideWith(() => _TestAuthNotifier(
                  User(id: 'sa_1', email: 'sa@airamp.edu', role: 'super_admin', fullName: 'Super Admin'),
                )),
                superAdminStatsProvider.overrideWith((ref) async => zeroStats),
                superAdminCampusComparisonProvider.overrideWith((ref) async => const []),
                superAdminEnrollmentTrajectoryProvider.overrideWith((ref) async => const []),
                schoolsListProvider.overrideWith(() => _ZeroSchoolsNotifier()),
                schoolAdminsProvider.overrideWith(() => _ZeroSchoolAdminsNotifier()),
              ],
              child: MaterialApp(
                home: Scaffold(
                  body: SuperAdminOverviewTab(
                    onNavigateTab: (_) {},
                    onOpenAddCampusDialog: () {},
                    onOpenAddAdminDialog: () {},
                  ),
                ),
              ),
            ),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull, reason: 'SuperAdminOverviewTab overflowed at $size');
          expect(find.text('No Assessment Data Recorded Yet'), findsOneWidget);
          expect(find.text('Well Balanced'), findsNothing);
          expect(find.text('100%'), findsNothing);
        }
        addTearDown(() => tester.view.resetPhysicalSize());
      });

      testWidgets('AdminWebAnalyticsView renders zero-state without overflow at 1280x900 and 375x812', (tester) async {
        for (final size in const [Size(1280, 900), Size(375, 812)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authProvider.overrideWith(() => _TestAuthNotifier(
                  User(id: 'adm_1', email: 'admin@airamp.edu', role: 'admin', fullName: 'Campus Admin', schoolId: 'sch_1'),
                )),
                subjectsProvider.overrideWith(() => _ZeroSubjectsNotifier()),
                sectionsProvider.overrideWith(() => _ZeroSectionsNotifier()),
                schoolsListProvider.overrideWith(() => _ZeroSchoolsNotifier()),
                adminAnalyticsProvider.overrideWith(() => _ZeroAdminAnalyticsNotifier()),
                campusAcademicTermProvider.overrideWith((ref, _) async => const {
                  'academic_year': 'AY 2025-2026',
                  'current_semester': '1st Semester',
                }),
                competencyHeatmapProvider.overrideWith((ref, _) async => const {
                  'students': <Map<String, dynamic>>[],
                  'competencies': <Map<String, dynamic>>[],
                  'cells': <String, Map<String, dynamic>>{},
                }),
              ],
              child: const MaterialApp(home: AdminWebAnalyticsView()),
            ),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull, reason: 'AdminWebAnalyticsView overflowed at $size');
          expect(find.text('0 Sections'), findsOneWidget);
          expect(find.text('0 of 0 Assigned (0%)'), findsOneWidget);
          expect(find.text('0 of 0 Assigned (100%)'), findsNothing);
        }
        addTearDown(() => tester.view.resetPhysicalSize());
      });

      testWidgets('AdminDashboardScreen renders zero-state without overflow at 375x812 across all 3 views', (tester) async {
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authProvider.overrideWith(() => _TestAuthNotifier(
                User(id: 'adm_1', email: 'admin@airamp.edu', role: 'admin', fullName: 'Campus Admin', schoolId: 'sch_1'),
              )),
              announcementsProvider.overrideWith(() => _ZeroAnnouncementsNotifier()),
              subjectsProvider.overrideWith(() => _ZeroSubjectsNotifier()),
              sectionsProvider.overrideWith(() => _ZeroSectionsNotifier()),
              adminAnalyticsProvider.overrideWith(() => _ZeroAdminAnalyticsNotifier()),
            ],
            child: const MaterialApp(home: AdminDashboardScreen()),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(find.text('0% Placed'), findsOneWidget);
        expect(find.text('100% Placed'), findsNothing);

        await tester.tap(find.byTooltip('Assessment Donut'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('4-Tier Framework'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        expect(find.text('80%'), findsNothing);
      });

      testWidgets('StudentAnalyticsSheet renders zero-state cleanly across tabs at 375x812, 320x640, and 1280x900', (tester) async {
        for (final entry in <MapEntry<Size, bool>>[
          const MapEntry(Size(375, 812), false),
          const MapEntry(Size(320, 640), false),
          const MapEntry(Size(1280, 900), true),
        ]) {
          tester.view.physicalSize = entry.key;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authProvider.overrideWith(() => _TestAuthNotifier(
                  User(id: 'std_1', email: 'student@airamp.edu', role: 'student', fullName: 'Student Zero'),
                )),
                studentCoursesProvider.overrideWith(() => _ZeroStudentCoursesNotifier()),
                studentProgressProvider.overrideWith(() => _ZeroStudentProgressNotifier()),
                studentQuizAssignmentsProvider.overrideWith(() => _ZeroStudentQuizAssignmentsNotifier()),
                studentFourTierAnalyticsProvider.overrideWith(() => _ZeroStudentFourTierNotifier()),
              ],
              child: MaterialApp(
                home: Scaffold(
                  body: StudentAnalyticsSheet(isDesktop: entry.value),
                ),
              ),
            ),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: 'StudentAnalyticsSheet tab 0 overflowed at ${entry.key}');

          for (final tab in const ['Strengths', 'Expected Grade', 'Next Steps']) {
            await tester.tap(find.text(tab));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 100));
            expect(tester.takeException(), isNull, reason: 'StudentAnalyticsSheet $tab overflowed at ${entry.key}');
            if (tab == 'Expected Grade') {
              expect(find.text('No Quiz Data'), findsOneWidget);
              expect(find.text('Expected: 92%'), findsNothing);
              expect(find.text('Expected: 68%'), findsNothing);
              expect(find.text('Expected: 84%'), findsNothing);
              expect(find.text('74%'), findsNothing);
            }
          }
        }
        addTearDown(() => tester.view.resetPhysicalSize());
      });

      testWidgets('StudentFourTierAnalyticsWidget renders without overflow at 375x812 (2.0x) and 320x640 (1.5x)', (tester) async {
        for (final entry in const <MapEntry<Size, double>>[
          MapEntry(Size(375, 812), 2.0),
          MapEntry(Size(320, 640), 1.5),
        ]) {
          final size = entry.key;
          final scale = entry.value;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                studentFourTierAnalyticsProvider.overrideWith(() => _ZeroStudentFourTierNotifier()),
              ],
              child: MaterialApp(
                home: Scaffold(
                  body: MediaQuery(
                    data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
                    child: const SingleChildScrollView(
                      child: StudentFourTierAnalyticsWidget(),
                    ),
                  ),
                ),
              ),
            ),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: 'StudentFourTierAnalyticsWidget overflowed at $size (${scale}x)');
        }
        addTearDown(() => tester.view.resetPhysicalSize());
      });

      testWidgets('TeacherDashboardScreen renders zero-state without overflow or mock strings at 1280x900 and 375x812', (tester) async {
        for (final size in const [Size(1280, 900), Size(375, 812)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authProvider.overrideWith(() => _TestAuthNotifier(
                  User(id: 'tch_1', email: 'teacher@airamp.edu', role: 'teacher', fullName: 'Faculty Zero'),
                )),
                teacherDashboardProvider.overrideWith(() => _ZeroTeacherDashboardNotifier()),
                teacherSubjectsProvider.overrideWith(() => _ZeroTeacherSubjectsNotifier()),
                teacherStudentsProvider.overrideWith(() => _ZeroTeacherStudentsNotifier()),
                teacherAnnouncementsProvider.overrideWith(() => _ZeroTeacherAnnouncementsNotifier()),
                teacherHandledSectionsProvider.overrideWith((ref) async => const []),
                teacherHandledSectionsDetailsProvider.overrideWith((ref) async => const []),
                teacherRecentSubmissionsProvider.overrideWith((ref, _) async => const []),
                todayTeacherSchedulesProvider.overrideWith((ref) async => const []),
                unreadNotificationsCountProvider.overrideWith((ref, _) async => 0),
              ],
              child: const MaterialApp(home: TeacherDashboardScreen()),
            ),
          );

          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull, reason: 'TeacherDashboardScreen overflowed at $size');
          expect(find.textContaining('Grade 12 - Sapphire'), findsNothing);
          expect(find.textContaining('std_mock'), findsNothing);
          expect(find.textContaining('Quiz 3'), findsNothing);
          expect(find.textContaining('local storage'), findsNothing);
        }
        addTearDown(() => tester.view.resetPhysicalSize());
      });

      test('TeacherDashboardNotifier and TeacherAnnouncementsNotifier reset section/student filters when authProvider switches teachers', () async {
        final dbHelper = DatabaseHelper();
        final db = await dbHelper.database;
        final suffix = DateTime.now().microsecondsSinceEpoch;
        final t1 = 'tch_filter_a_$suffix';
        final t2 = 'tch_filter_b_$suffix';

        await db.insert('users', {
          'id': t1,
          'email': '$t1@test.edu',
          'password': 'Password@123',
          'role': 'teacher',
          'full_name': 'Teacher Alpha',
          'school_id': 'sch_main',
          'created_at': '2026-01-01T00:00:00Z',
        });
        await db.insert('users', {
          'id': t2,
          'email': '$t2@test.edu',
          'password': 'Password@123',
          'role': 'teacher',
          'full_name': 'Teacher Beta',
          'school_id': 'sch_main',
          'created_at': '2026-01-01T00:00:00Z',
        });

        final authNotifier = _TestAuthNotifier(
          User(id: t1, email: '$t1@test.edu', role: 'teacher', fullName: 'Teacher Alpha'),
        );
        final container = ProviderContainer(
          overrides: [
            authProvider.overrideWith(() => authNotifier),
          ],
        );
        addTearDown(container.dispose);

        final dashNotifier = container.read(teacherDashboardProvider.notifier);
        final annNotifier = container.read(teacherAnnouncementsProvider.notifier);

        await dashNotifier.reload(section: '10-Alpha', studentId: 'std_a');
        await annNotifier.reload(sectionFilter: '10-Alpha');

        expect(dashNotifier.currentSection, equals('10-Alpha'));
        expect(dashNotifier.currentStudentId, equals('std_a'));
        expect(annNotifier.selectedSection, equals('10-Alpha'));

        authNotifier.switchUser(
          User(id: t2, email: '$t2@test.edu', role: 'teacher', fullName: 'Teacher Beta'),
        );
        // Trigger rebuild of providers watching authProvider
        container.read(teacherDashboardProvider);
        container.read(teacherAnnouncementsProvider);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(dashNotifier.currentSection, isNull);
        expect(dashNotifier.currentStudentId, isNull);
        expect(annNotifier.selectedSection, equals('All Handled Sections'));
      });
    });
  });
}
