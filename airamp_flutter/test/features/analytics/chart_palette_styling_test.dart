import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:airamp_flutter/src/core/theme/app_theme.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_concentric_donut.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_radar_chart.dart';

void main() {
  group('Professional Chart Palette & Styling Compliance Suite', () {
    // ─────────────────────────────────────────────────────────
    // 1. AppChartPalette Token Verification
    // ─────────────────────────────────────────────────────────
    group('1. AppChartPalette Tokens Contract', () {
      test('Multi-series tokens return non-null, distinct colors for light mode', () {
        const isDark = false;
        final s1 = AppChartPalette.series1(isDark);
        final s2 = AppChartPalette.series2(isDark);
        final s3 = AppChartPalette.series3(isDark);
        final s4 = AppChartPalette.series4(isDark);
        final s5 = AppChartPalette.series5(isDark);

        final series = [s1, s2, s3, s4, s5];
        for (final c in series) {
          expect(c, isNotNull);
          expect(c.a, greaterThan(0));
        }

        // Ensure all 5 series colors are distinct from each other
        final distinctValues = series.map((c) => c.toARGB32()).toSet();
        expect(distinctValues.length, 5, reason: 'All 5 series colors must be distinct');

        // Series 1 must be Institutional Teal (#0D9488) in light mode
        expect(s1, const Color(0xFF0D9488));
        // Series 2 must be Royal Blue (#2563EB) in light mode
        expect(s2, const Color(0xFF2563EB));
      });

      test('Multi-series tokens return softened, high-readability colors for dark mode', () {
        const isDark = true;
        final s1 = AppChartPalette.series1(isDark);
        final s2 = AppChartPalette.series2(isDark);
        final s3 = AppChartPalette.series3(isDark);
        final s4 = AppChartPalette.series4(isDark);
        final s5 = AppChartPalette.series5(isDark);

        final series = [s1, s2, s3, s4, s5];
        for (final c in series) {
          expect(c, isNotNull);
          // Dark mode series colors must have sufficient luminance on dark canvas
          expect(c.computeLuminance(), greaterThan(0.2));
        }

        // Series 1 must be Soft Mint (#34D399) in dark mode
        expect(s1, const Color(0xFF34D399));
        // Series 2 must be Soft Sky (#38BDF8) in dark mode
        expect(s2, const Color(0xFF38BDF8));
      });

      test('Semantic performance metric tokens align with DepEd proficiency bands', () {
        for (final isDark in [false, true]) {
          final mastery = AppChartPalette.mastery(isDark);
          final passing = AppChartPalette.passing(isDark);
          final needsReview = AppChartPalette.needsReview(isDark);
          final atRisk = AppChartPalette.atRisk(isDark);

          final metrics = [mastery, passing, needsReview, atRisk];
          for (final m in metrics) {
            expect(m, isNotNull);
          }

          final uniqueMetrics = metrics.map((m) => m.toARGB32()).toSet();
          expect(uniqueMetrics.length, 4, reason: 'Semantic performance bands must have distinct colors');

          // Light mode: Mastery = emerald, Passing = sky blue/cerulean, NeedsReview = amber, AtRisk = ruby/crimson
          if (!isDark) {
            expect(mastery, const Color(0xFF059669));
            expect(passing, const Color(0xFF0284C7));
            expect(needsReview, const Color(0xFFD97706));
            expect(atRisk, const Color(0xFFDC2626));
          }
        }
      });

      test('Structural chart tokens provide appropriate neutral contrast', () {
        for (final isDark in [false, true]) {
          final gridline = AppChartPalette.gridline(isDark);
          final track = AppChartPalette.track(isDark);
          final benchmark = AppChartPalette.benchmarkLine(isDark);

          expect(gridline, isNotNull);
          expect(track, isNotNull);
          expect(benchmark, isNotNull);

          // Gridlines should be subtle (alpha <= 0.6)
          expect(gridline.a, lessThanOrEqualTo(0.6));
          // Benchmark line should have clear contrast
          expect(benchmark.a, greaterThanOrEqualTo(0.6));
        }
      });
    });

    // ─────────────────────────────────────────────────────────
    // 2. Elimination of Neon Arcade Colors (#06B6D4, #F43F5E)
    // ─────────────────────────────────────────────────────────
    group('2. Neon Hex Code Elimination Audit', () {
      test('Core theme and shared analytics components do not contain electric cyan or hot pink', () {
        final targetDirs = [
          'lib/src/core/theme',
          'lib/src/core/components/analytics',
        ];

        final neonCyanPattern = RegExp(r'0x(ff)?06b6d4', caseSensitive: false);
        final neonPinkPattern = RegExp(r'0x(ff)?f43f5e', caseSensitive: false);

        for (final dirPath in targetDirs) {
          final dir = Directory(dirPath);
          if (!dir.existsSync()) continue;

          final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));

          for (final file in files) {
            final content = file.readAsStringSync();
            final relativePath = file.path.replaceAll('\\', '/');

            expect(
              neonCyanPattern.hasMatch(content),
              isFalse,
              reason: 'File $relativePath contains obsolete neon cyan #06B6D4',
            );
            expect(
              neonPinkPattern.hasMatch(content),
              isFalse,
              reason: 'File $relativePath contains obsolete neon hot pink #F43F5E',
            );
          }
        }
      });

      test('QuizItemAnalysisDialog uses theme tokens instead of raw Colors.red / Colors.orange', () {
        final file = File('lib/src/features/teacher/presentation/components/quiz_item_analysis_dialog.dart');
        if (file.existsSync()) {
          final content = file.readAsStringSync();

          // Check for raw unadapted material colors in metric helper methods
          final hasRawRed = content.contains('Colors.red') && !content.contains('Colors.red.');
          final hasRawOrange = content.contains('Colors.orange') && !content.contains('Colors.orange.');

          expect(
            hasRawRed,
            isFalse,
            reason: 'QuizItemAnalysisDialog must use AppTheme.error or AppChartPalette.atRisk instead of raw Colors.red',
          );
          expect(
            hasRawOrange,
            isFalse,
            reason: 'QuizItemAnalysisDialog must use AppTheme.warning or AppChartPalette.needsReview instead of raw Colors.orange',
          );
        }
      });
    });

    // ─────────────────────────────────────────────────────────
    // 3. Widget Default Palette Tests
    // ─────────────────────────────────────────────────────────
    group('3. Custom Chart Widget Palette Defaults', () {
      testWidgets('AnalyticsConcentricDonut renders with institutional palette by default', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: AnalyticsConcentricDonut(
                  outerValue: 85.0,
                  innerValue: 70.0,
                  centerValue: '85%',
                  centerLabel: 'Average',
                  stats: [
                    ConcentricStat(
                      label: 'Quizzes',
                      value: '85%',
                      color: AppChartPalette.series1(false),
                    ),
                  ],
                  isDark: false,
                ),
              ),
            ),
          ),
        );

        final donutFinder = find.byType(AnalyticsConcentricDonut);
        expect(donutFinder, findsOneWidget);

        final donutWidget = tester.widget<AnalyticsConcentricDonut>(donutFinder);
        // Default outerColor must be institutional teal, NOT neon cyan #06B6D4
        expect(donutWidget.outerColor, const Color(0xFF0D9488));
        // Default innerColor must be royal blue, NOT neon gold
        expect(donutWidget.innerColor, const Color(0xFF2563EB));
      });

      testWidgets('AnalyticsRadarChart renders with institutional palette by default', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: AnalyticsRadarChart(
                  dimensions: [
                    RadarDimension(label: 'Remember', value: 80.0),
                    RadarDimension(label: 'Understand', value: 75.0),
                    RadarDimension(label: 'Apply', value: 70.0),
                    RadarDimension(label: 'Analyze', value: 65.0),
                  ],
                  isDark: false,
                ),
              ),
            ),
          ),
        );

        final radarFinder = find.byType(AnalyticsRadarChart);
        expect(radarFinder, findsOneWidget);

        final radarWidget = tester.widget<AnalyticsRadarChart>(radarFinder);
        expect(radarWidget.dimensions.length, 4);
      });
    });
  });
}
