import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:airamp_flutter/src/features/student/presentation/components/student_analytics_sheet.dart';
import 'package:airamp_flutter/src/features/student/data/student_repository.dart';

class _MockCoursesNotifier extends StudentCoursesNotifier {
  final List<Map<String, dynamic>> _data;
  _MockCoursesNotifier(this._data);

  @override
  List<Map<String, dynamic>> build() => _data;
}

class _MockProgressNotifier extends StudentProgressNotifier {
  final Map<String, dynamic> _data;
  _MockProgressNotifier(this._data);

  @override
  Map<String, dynamic> build() => _data;
}

class _MockQuizzesNotifier extends StudentQuizAssignmentsNotifier {
  final List<Map<String, dynamic>> _data;
  _MockQuizzesNotifier(this._data);

  @override
  List<Map<String, dynamic>> build() => _data;
}

class _MockFourTierNotifier extends StudentFourTierAnalyticsNotifier {
  final Map<String, dynamic> _data;
  _MockFourTierNotifier(this._data);

  @override
  Map<String, dynamic> build() => _data;

  @override
  Future<void> loadAnalytics([String? studentId, String? section]) async {}
}

void main() {
  final mockCourses = [
    {
      'id': 1,
      'code': 'CS101',
      'subject_code': 'CS101',
      'name': 'Introduction to Flutter & Dart',
      'completed_los': 1,
      'total_los': 3,
    },
    {
      'id': 2,
      'code': 'CS202',
      'subject_code': 'CS202',
      'name': 'Mobile UI & State Management',
      'completed_los': 0,
      'total_los': 1,
    },
  ];

  final mockProgress = {
    'activeCourses': 2,
    'completed': 1,
    'total': 4,
    'pending': 3,
    'average': 78.5,
    'best': 85.0,
    'totalAttempts': 2,
    'passedAttempts': 2,
  };

  final mockQuizzes = [
    {
      'quiz_id': 101,
      'title': 'CS101: Midterm Quiz Assessment',
      'subject_code': 'CS101',
      'status': 'pending',
      'due_date': '2026-10-27T23:59:59.000', // overdue
    },
  ];

  final mockFourTier = <String, dynamic>{
    'activeCourses': 2,
    'totalLos': 4,
    'completedLos': 1,
    'loCompletionRate': 25,
    'totalAttempts': 2,
    'passedAttempts': 2,
    'passRate': 100,
    'avgScore': 79,
    'totalSubmissions': 1,
    'onTimeSubmissions': 1,
    'lateSubmissions': 0,
    'avgSubmissionScore': 85,
    'subjectAttainments': [
      {
        'id': 1,
        'name': 'Introduction to Flutter & Dart',
        'code': 'CS101',
        'avgScore': 82,
        'attemptsCount': 2,
        'totalLos': 3,
        'completedLos': 1,
      },
      {
        'id': 2,
        'name': 'Mobile UI & State Management',
        'code': 'CS202',
        'avgScore': 0,
        'attemptsCount': 0,
        'totalLos': 1,
        'completedLos': 0,
      },
    ],
    'weakestSubject': null,
    'strongestSubject': null,
    'bloomsProfile': [
      {'label': 'Remember', 'value': 82.0},
      {'label': 'Understand', 'value': 85.0},
      {'label': 'Apply', 'value': 79.0},
      {'label': 'Analyze', 'value': 74.0},
      {'label': 'Evaluate', 'value': 80.0},
      {'label': 'Create', 'value': 85.0},
    ],
    'rapidAttemptCount': 0,
    'projectedScore': 81,
    'gradeLetter': 'B',
    'riskLevel': 'Low Risk',
    'trajectoryPoints': [
      {'label': 'Q1', 'value': 72.0},
      {'label': 'Q2', 'value': 85.0},
    ],
    'recommendations': <Map<String, dynamic>>[],
  };

  Widget buildSheet({required bool isDesktop}) {
    return ProviderScope(
      overrides: [
        studentCoursesProvider.overrideWith(() => _MockCoursesNotifier(mockCourses)),
        studentProgressProvider.overrideWith(() => _MockProgressNotifier(mockProgress)),
        studentQuizAssignmentsProvider.overrideWith(() => _MockQuizzesNotifier(mockQuizzes)),
        studentFourTierAnalyticsProvider.overrideWith(() => _MockFourTierNotifier(mockFourTier)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: isDesktop
              ? const Center(child: StudentAnalyticsSheet(isDesktop: true))
              : const Align(
                  alignment: Alignment.bottomCenter,
                  child: StudentAnalyticsSheet(isDesktop: false),
                ),
        ),
      ),
    );
  }

  testWidgets('1. StudentAnalyticsSheet renders My Record (Descriptive) analytics by default', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildSheet(isDesktop: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('My Progress & Analytics'), findsOneWidget);
    expect(find.text('My Record'), findsOneWidget);
    expect(find.text('Strengths'), findsOneWidget);
    expect(find.text('Expected Grade'), findsOneWidget);
    expect(find.text('Next Steps'), findsOneWidget);

    expect(find.text('Active Subjects'), findsOneWidget);
    expect(find.text('Lessons Done'), findsOneWidget);
    expect(find.text('To Do'), findsOneWidget);
    expect(find.text('Subject Progress'), findsOneWidget);
    expect(find.text('CS101'), findsOneWidget);
    expect(find.text('CS202'), findsOneWidget);
  });

  testWidgets('2. Tapping Strengths tab transitions to diagnostic breakdown and skills check', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildSheet(isDesktop: true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Strengths'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Lessons Mastered'), findsOneWidget);
    expect(find.text('Quizzes Passed'), findsOneWidget);
    expect(find.text('Quiz Average'), findsOneWidget);
    expect(find.text('Subject Strengths & Skills Check'), findsOneWidget);
    expect(find.text('Subject Mastery Breakdown'), findsOneWidget);
  });

  testWidgets('3. Tapping Expected Grade tab transitions to pace forecast and passing outlook', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildSheet(isDesktop: true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Expected Grade'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Study Pace & Timeline'), findsOneWidget);
    expect(find.text('Passing Outlook (75%+)'), findsOneWidget);
    expect(find.text('Subject Passing Outlook'), findsOneWidget);
    expect(find.text('Needs Review: 1 Waiting Quiz'), findsOneWidget);
  });

  testWidgets('4. Tapping Next Steps tab renders prioritized actionable interventions with CTAs', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildSheet(isDesktop: true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next Steps'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Recommended Steps to Improve'), findsOneWidget);
    expect(find.text('Top 3 Steps'), findsOneWidget);
    expect(find.text('Take Quiz Now'), findsOneWidget);
    expect(find.text('Open Subject'), findsOneWidget);
    expect(find.text('View Schedule'), findsOneWidget);
    expect(find.text('Next Goals & Study Tips'), findsOneWidget);
  });

  testWidgets('5. Mobile viewport (375x812) renders all 4 tabs without overflow', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildSheet(isDesktop: false));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('My Record'), findsOneWidget);
    expect(find.text('Strengths'), findsOneWidget);
    expect(find.text('Expected Grade'), findsOneWidget);
    expect(find.text('Next Steps'), findsOneWidget);

    await tester.tap(find.text('Strengths'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Subject Strengths & Skills Check'), findsOneWidget);

    await tester.tap(find.text('Expected Grade'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Study Pace & Timeline'), findsOneWidget);

    await tester.tap(find.text('Next Steps'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Recommended Steps to Improve'), findsOneWidget);
  });
}
