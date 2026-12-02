import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:airamp_flutter/src/core/components/empty_state.dart';
import 'package:airamp_flutter/src/features/auth/application/auth_provider.dart';
import 'package:airamp_flutter/src/features/teacher/presentation/components/class_overview_widget.dart';
import 'package:airamp_flutter/src/features/teacher/presentation/components/quiz_item_analysis_dialog.dart';
import 'package:airamp_flutter/src/features/teacher/data/teacher_repository.dart';
import 'package:airamp_flutter/src/features/teacher/data/teacher_schedule_repository.dart';
import 'package:airamp_flutter/src/features/teacher/domain/item_analysis_model.dart';

class _StubTeacherAuthNotifier extends AuthNotifier {
  @override
  User? build() => User(
    id: 'teacher_1',
    email: 't@school.edu',
    fullName: 'Teacher Test',
    role: 'teacher',
  );
}

class _StubTeacherStudentsNotifier extends TeacherStudentsNotifier {
  @override
  List<Map<String, dynamic>> build() => const [
    {
      'id': 'std_1',
      'full_name': 'Student With Very Long Full Name For Narrow Viewport',
      'section': '11-STEM-A',
      'completed_los': 0,
      'enrolled_subjects': 2,
    },
  ];
}

void main() {
  final sampleReport = ItemAnalysisReport(
    quizId: 2,
    quizTitle: 'Flutter & Dart Assessment',
    subjectName: 'Computer Programming',
    subjectCode: 'CP101',
    totalQuestions: 2,
    totalAttempts: 1,
    passingScore: 70.0,
    meanScore: 100.0,
    medianScore: 100.0,
    passRate: 100.0,
    kr20Reliability: null,
    reliabilityRating: 'N/A',
    meanDifficulty: 1.0,
    meanDiscrimination: 0.0,
    retainCount: 2,
    reviseCount: 0,
    discardCount: 0,
    checkKeyCount: 0,
    questions: const [
      QuestionItemAnalysis(
        index: 1,
        questionId: 10,
        questionText: 'What is Flutter?',
        correctOption: 'A',
        optionTexts: {'A': 'UI toolkit', 'B': 'Database', 'C': 'Server', 'D': 'IDE'},
        totalSelections: {'A': 1, 'B': 0, 'C': 0, 'D': 0},
        selectionPercentages: {'A': 100.0, 'B': 0.0, 'C': 0.0, 'D': 0.0},
        upperGroupSelections: {'A': 1, 'B': 0, 'C': 0, 'D': 0},
        lowerGroupSelections: {'A': 1, 'B': 0, 'C': 0, 'D': 0},
        skippedCount: 0,
        totalRespondents: 1,
        difficultyIndex: 1.0,
        difficultyLabel: 'Very Easy',
        discriminationIndex: 0.0,
        discriminationLabel: 'Poor',
        recommendation: ItemAction.retain,
        recommendationLabel: 'Retain Item',
        distractorWarnings: [],
        pedagogicalAdvice: 'High-performing item.',
      ),
    ],
  );

  final sampleReportZeroAttempts = ItemAnalysisReport.empty(
    quizId: 3,
    quizTitle: 'Unattempted Quiz',
  );

  group('QuizItemAnalysisDialog & Psychometrics Robustness', () {
    testWidgets('1. Does not crash when first quiz in list is filtered out (safe DropdownButton value)', (tester) async {
      final quizzes = [
        {
          'id': 1,
          'title': 'Diagnostic Quiz Sprint',
          'subject_name': 'Science',
          'subject_code': 'SCI',
          'question_count': 5,
          'attempt_count': 0,
        },
        {
          'id': 2,
          'title': 'Flutter & Dart Assessment',
          'subject_name': 'Programming',
          'subject_code': 'PROG',
          'question_count': 2,
          'attempt_count': 1,
        },
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherQuizzesForAnalysisProvider(null).overrideWith((ref) async => quizzes),
            quizItemAnalysisProvider(1).overrideWith((ref) async => sampleReport),
            quizItemAnalysisProvider(2).overrideWith((ref) async => sampleReport),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: QuizItemAnalysisDialog(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Quiz Item Analysis'), findsOneWidget);
      expect(find.text('Flutter & Dart Assessment (1 students · 2 questions)'), findsOneWidget);
    });

    testWidgets('2. Gracefully renders empty state when quiz list is completely empty or filtered out', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherQuizzesForAnalysisProvider(null).overrideWith((ref) async => []),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: QuizItemAnalysisDialog(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('No quizzes available for analysis yet.'), findsOneWidget);
    });

    testWidgets('3. Renders single-attempt quiz and small sample warning cleanly without overflow', (tester) async {
      final quizzes = [
        {
          'id': 2,
          'title': 'Flutter & Dart Assessment',
          'subject_name': 'Programming',
          'subject_code': 'PROG',
          'question_count': 2,
          'attempt_count': 1,
        },
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherQuizzesForAnalysisProvider(null).overrideWith((ref) async => quizzes),
            quizItemAnalysisProvider(2).overrideWith((ref) async => sampleReport),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: QuizItemAnalysisDialog(initialQuizId: 2),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Initial Assessment Phase (1 submission)'), findsOneWidget);
      expect(find.text('100.0 pts'), findsOneWidget);
      expect(find.text('Pass Rate: 100%'), findsOneWidget);
    });

    testWidgets('4. Handles zero attempts quiz state with actionable refresh and delete controls', (tester) async {
      final quizzes = [
        {
          'id': 3,
          'title': 'Unattempted Quiz',
          'subject_name': 'Programming',
          'subject_code': 'PROG',
          'question_count': 5,
          'attempt_count': 0,
        },
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherQuizzesForAnalysisProvider(null).overrideWith((ref) async => quizzes),
            quizItemAnalysisProvider(3).overrideWith((ref) async => sampleReportZeroAttempts),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: QuizItemAnalysisDialog(initialQuizId: 3),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('No Student Submissions Yet'), findsOneWidget);
      expect(find.text('Refresh Submissions'), findsOneWidget);
    });

    testWidgets('5. Toggling "With submissions only" adjusts selection without crashing', (tester) async {
      final quizzes = [
        {
          'id': 10,
          'title': 'Draft Quiz Without Submissions',
          'subject_name': 'Math',
          'subject_code': 'M101',
          'question_count': 5,
          'attempt_count': 0,
        },
        {
          'id': 20,
          'title': 'Final Exam with Submissions',
          'subject_name': 'Math',
          'subject_code': 'M101',
          'question_count': 10,
          'attempt_count': 15,
        },
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherQuizzesForAnalysisProvider(null).overrideWith((ref) async => quizzes),
            quizItemAnalysisProvider(10).overrideWith((ref) async => sampleReportZeroAttempts),
            quizItemAnalysisProvider(20).overrideWith((ref) async => sampleReport),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: QuizItemAnalysisDialog(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Tap "With submissions only" filter
      final filterToggle = find.text('With submissions only');
      expect(filterToggle, findsOneWidget);
      await tester.tap(filterToggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
    });

    testWidgets('6. QuizItemAnalysisDialog renders populated and zero-state without overflow at 375x812 and 320x640 (1.0x & 2.0x)', (tester) async {
      addTearDown(() => tester.view.resetPhysicalSize());

      final quizzes = [
        {
          'id': 2,
          'title': 'Comprehensive Long Title Flutter & Dart Psychometric Assessment Quiz',
          'subject_name': 'Computer Programming & Software Engineering',
          'subject_code': 'CP101-LONG-CODE',
          'question_count': 2,
          'attempt_count': 1,
        },
        {
          'id': 3,
          'title': 'Unattempted Quiz With Long Descriptive Name',
          'subject_name': 'Programming',
          'subject_code': 'PROG',
          'question_count': 5,
          'attempt_count': 0,
        },
      ];

      for (final entry in const <MapEntry<Size, double>>[
        MapEntry(Size(375, 812), 1.0),
        MapEntry(Size(375, 812), 2.0),
        MapEntry(Size(320, 640), 1.0),
        MapEntry(Size(320, 640), 2.0),
      ]) {
        tester.view.physicalSize = entry.key;
        tester.view.devicePixelRatio = 1.0;

        // Populated report
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('pop_${entry.key}_${entry.value}'),
            overrides: [
              teacherQuizzesForAnalysisProvider(null).overrideWith((ref) async => quizzes),
              quizItemAnalysisProvider(2).overrideWith((ref) async => sampleReport),
              quizItemAnalysisProvider(3).overrideWith((ref) async => sampleReportZeroAttempts),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: entry.key,
                  textScaler: TextScaler.linear(entry.value),
                ),
                child: const Scaffold(
                  body: QuizItemAnalysisDialog(initialQuizId: 2),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          tester.takeException(),
          isNull,
          reason: 'QuizItemAnalysisDialog populated overflowed at ${entry.key} (${entry.value}x)',
        );

        // Zero-state report
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('zero_${entry.key}_${entry.value}'),
            overrides: [
              teacherQuizzesForAnalysisProvider(null).overrideWith((ref) async => quizzes),
              quizItemAnalysisProvider(2).overrideWith((ref) async => sampleReport),
              quizItemAnalysisProvider(3).overrideWith((ref) async => sampleReportZeroAttempts),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: entry.key,
                  textScaler: TextScaler.linear(entry.value),
                ),
                child: const Scaffold(
                  body: QuizItemAnalysisDialog(initialQuizId: 3),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          tester.takeException(),
          isNull,
          reason: 'QuizItemAnalysisDialog zero-state overflowed at ${entry.key} (${entry.value}x)',
        );
      }
    });

    testWidgets('7. ClassOverviewWidget, TodayScheduleBanner & AppEmptyState render without overflow at 320x640 (1.0x & 2.0x)', (tester) async {
      addTearDown(() => tester.view.resetPhysicalSize());

      for (final scale in const [1.0, 2.0]) {
        const size = Size(320, 640);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authProvider.overrideWith(() => _StubTeacherAuthNotifier()),
              teacherStudentsProvider.overrideWith(() => _StubTeacherStudentsNotifier()),
              teacherHandledSectionsProvider.overrideWith((ref) async => ['11-STEM-A']),
              todayTeacherSchedulesProvider.overrideWith((ref) async => const []),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        const TodayScheduleBanner(),
                        const ClassOverviewWidget(),
                        AppEmptyState(
                          title: 'No Assessments Yet',
                          message: 'Create an assessment to get started.',
                          actionLabel: 'Create New Comprehensive Assessment',
                          onAction: () {},
                          secondaryActionLabel: 'Import Existing Question Bank',
                          onSecondaryAction: () {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: 'Teacher shared widgets overflowed at 320x640 (${scale}x)',
        );
      }
    });
  });
}
