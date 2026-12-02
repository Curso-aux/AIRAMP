import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:airamp_flutter/src/core/components/lo_mastery_matrix.dart';
import 'package:airamp_flutter/src/features/auth/application/auth_provider.dart';
import 'package:airamp_flutter/src/features/teacher/data/teacher_repository.dart';

class _StubAuthNotifier extends AuthNotifier {
  final User? _user;
  _StubAuthNotifier(this._user);

  @override
  User? build() => _user;
}

void main() {
  final sampleTeacher = User(
    id: 'teacher_1',
    email: 'teacher@school.edu',
    fullName: 'Sir John Reyes',
    role: 'teacher',
  );

  final sampleHeatmapData = <String, dynamic>{
    'subjects': [
      {'id': 1, 'subject_code': 'MATH-11', 'name': 'General Mathematics'},
      {
        'id': 2,
        'subject_code': 'SCI-11-LONG-SUBJECT-CODE',
        'name': 'Earth and Life Science Extended Curriculum',
      },
    ],
    'sections': ['11-STEM-A', '11-STEM-B'],
    'students': [
      {'id': 'std_1', 'name': 'Juan Dela Cruz', 'section': '11-STEM-A'},
      {'id': 'std_2', 'name': 'Maria Clara Santos', 'section': '11-STEM-B'},
    ],
    'matrix': [
      {
        'id': 10,
        'code': 'LO-01',
        'title': 'Evaluate Rational Functions & Asymptotes',
        'topicTitle': 'Functions & Graphs',
        'subjectName': 'General Mathematics',
        'passingScore': 75,
        'sections': {
          '11-STEM-A': {
            'avgScore': 88.0,
            'passRate': 100.0,
            'attemptsCount': 5,
            'passedCount': 5,
            'tier': 'mastered',
            'attempts': [
              {
                'student_name': 'Juan Dela Cruz',
                'percentage': 88,
                'is_passed': 1,
                'attempted_at': '2026-11-10',
              },
            ],
          },
          '11-STEM-B': {
            'avgScore': 62.0,
            'passRate': 50.0,
            'attemptsCount': 4,
            'passedCount': 2,
            'tier': 'developing',
            'attempts': <Map<String, dynamic>>[],
          },
        },
        'students': {
          'std_1': {
            'avgScore': 88.0,
            'passRate': 100.0,
            'attemptsCount': 2,
            'passedCount': 2,
            'tier': 'mastered',
            'attempts': <Map<String, dynamic>>[],
          },
          'std_2': {
            'avgScore': 62.0,
            'passRate': 0.0,
            'attemptsCount': 1,
            'passedCount': 0,
            'tier': 'developing',
            'attempts': <Map<String, dynamic>>[],
          },
        },
        'overall': {
          'avgScore': 76.0,
          'passRate': 78.0,
          'attemptsCount': 9,
          'passedCount': 7,
          'tier': 'proficient',
          'attempts': <Map<String, dynamic>>[],
        },
      },
      {
        'id': 11,
        'code': 'LO-02',
        'title': 'Analyze Logarithmic Equations',
        'topicTitle': 'Exponential & Logs',
        'subjectName': 'General Mathematics',
        'passingScore': 75,
        'sections': {
          '11-STEM-A': {
            'avgScore': 45.0,
            'passRate': 20.0,
            'attemptsCount': 5,
            'passedCount': 1,
            'tier': 'needs_help',
            'attempts': <Map<String, dynamic>>[],
          },
          '11-STEM-B': {
            'avgScore': null,
            'passRate': null,
            'attemptsCount': 0,
            'passedCount': 0,
            'tier': 'unassessed',
            'attempts': <Map<String, dynamic>>[],
          },
        },
        'students': <String, dynamic>{},
        'overall': {
          'avgScore': 45.0,
          'passRate': 20.0,
          'attemptsCount': 5,
          'passedCount': 1,
          'tier': 'needs_help',
          'attempts': <Map<String, dynamic>>[],
        },
      },
    ],
  };

  Widget buildMatrix({
    Size size = const Size(390, 844),
    double textScale = 1.0,
    Map<String, dynamic>? data,
  }) {
    return ProviderScope(
      overrides: [
        authProvider.overrideWith(() => _StubAuthNotifier(sampleTeacher)),
        competencyHeatmapProvider.overrideWith(
          (ref, params) async => data ?? sampleHeatmapData,
        ),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: const Scaffold(
            body: SingleChildScrollView(
              child: LoMasteryMatrix(teacherId: 'teacher_1'),
            ),
          ),
        ),
      ),
    );
  }

  group('LoMasteryMatrix UI & Mobile UX Tests', () {
    testWidgets('1. Renders dimension switcher, subject filter, legend, and competency grid', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildMatrix(size: const Size(390, 844)));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Sections'), findsOneWidget);
      expect(find.text('Students'), findsOneWidget);
      expect(find.text('All Active Subjects'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      expect(find.text('Mastered (≥85%)'), findsOneWidget);
      expect(find.text('Proficient (70–84%)'), findsOneWidget);
      expect(find.text('Developing (50–69%)'), findsOneWidget);
      expect(find.text('Needs Support (<50%)'), findsOneWidget);
      expect(find.text('Not Assessed'), findsOneWidget);

      expect(find.text('COMPETENCY'), findsOneWidget);
      expect(find.text('Class Avg'), findsOneWidget);
      expect(find.text('LO-01'), findsOneWidget);
      expect(find.text('11-STEM-A'), findsOneWidget);
    });

    testWidgets('2. Search bar filters competency rows live', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildMatrix(size: const Size(390, 844)));
      await tester.pumpAndSettle();

      expect(find.text('LO-01'), findsOneWidget);
      expect(find.text('LO-02'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Logarithmic');
      await tester.pumpAndSettle();

      expect(find.text('LO-01'), findsNothing);
      expect(find.text('LO-02'), findsOneWidget);
    });

    testWidgets('3. Switching between Sections and Students dimension updates column headers', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildMatrix(size: const Size(390, 844)));
      await tester.pumpAndSettle();

      expect(find.text('Class Avg'), findsOneWidget);
      expect(find.text('11-STEM-A'), findsOneWidget);

      await tester.tap(find.text('Students'));
      await tester.pumpAndSettle();

      expect(find.text('Section Avg'), findsOneWidget);
      expect(find.text('Juan Dela Cruz'), findsOneWidget);

      await tester.tap(find.text('Sections'));
      await tester.pumpAndSettle();

      expect(find.text('Class Avg'), findsOneWidget);
    });

    testWidgets('4. Tapping a heatmap cell opens detailed drill-down modal', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildMatrix(size: const Size(390, 844)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('88%'));
      await tester.pumpAndSettle();

      expect(find.text('Score Mastery'), findsOneWidget);
      expect(find.text('Pass Rate'), findsOneWidget);
      expect(find.text('Recorded Attempts'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Score Mastery'), findsNothing);
    });

    testWidgets('5. Renders without RenderFlex overflow at 375x812 and 320x640 across 1.0x and 2.0x text scales', (tester) async {
      addTearDown(() => tester.view.resetPhysicalSize());

      for (final entry in const <MapEntry<Size, double>>[
        MapEntry(Size(375, 812), 1.0),
        MapEntry(Size(375, 812), 2.0),
        MapEntry(Size(320, 640), 1.0),
        MapEntry(Size(320, 640), 2.0),
      ]) {
        tester.view.physicalSize = entry.key;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          buildMatrix(size: entry.key, textScale: entry.value),
        );
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: 'LoMasteryMatrix overflowed at ${entry.key} (${entry.value}x)',
        );
      }
    });
  });
}
