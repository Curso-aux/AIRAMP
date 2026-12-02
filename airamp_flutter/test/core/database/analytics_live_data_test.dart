import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:airamp_flutter/src/core/database/database_helper.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_concentric_donut.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_donut_chart.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_lollipop_chart.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_multi_line_chart.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_radar_chart.dart';
import 'package:airamp_flutter/src/core/components/analytics/analytics_trend_chart.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Core Database Analytics Live Data Suite', () {
    late DatabaseHelper helper;
    late Database db;

    Future<void> insertUser({
      required String id,
      required String email,
      required String role,
      String fullName = 'Test User',
      String password = 'Password@123',
      String? schoolId,
      String? section,
      String studentType = 'regular',
      String? grade,
      int isArchived = 0,
    }) async {
      await db.insert('users', {
        'id': id,
        'email': email,
        'password': password,
        'role': role,
        'full_name': fullName,
        'school_id': schoolId ?? 'sch_main',
        'student_type': studentType,
        'created_at': DateTime.now().toIso8601String(),
        'section': ?section,
        'grade': ?grade,
        'is_archived': isArchived,
      });
    }

    Future<int> insertSubject({
      int? id,
      required String name,
      required String code,
      String? teacherId,
      String? teacherName,
      String schoolId = 'sch_main',
      String description = 'Course syllabus and competencies',
    }) async {
      return await db.insert('subjects', {
        'id': ?id,
        'name': name,
        'subject_code': code,
        'description': description,
        'teacher_id': ?teacherId,
        'teacher_name': ?teacherName,
        'school_id': schoolId,
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    Future<int> insertSection({
      int? id,
      required String name,
      String schoolId = 'sch_main',
      String grade = 'Grade 10',
      String description = 'Regular section',
      int studentCount = 0,
    }) async {
      return await db.insert('sections', {
        'id': ?id,
        'name': name,
        'school_id': schoolId,
        'grade': grade,
        'description': description,
        'student_count': studentCount,
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    setUp(() async {
      DatabaseHelper.resetForTesting();
      helper = DatabaseHelper();
      db = await helper.database;

      // Defensive schema compatibility for DatabaseHelper queries
      try {
        await db.execute('ALTER TABLE quiz_attempts ADD COLUMN completed_at TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE assignments ADD COLUMN max_points INTEGER DEFAULT 100');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE submissions ADD COLUMN score REAL');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE submissions ADD COLUMN is_late INTEGER DEFAULT 0');
      } catch (_) {}

      // Clean tables between tests to ensure test isolation
      await db.delete('quiz_attempts');
      await db.delete('quiz_assignments');
      await db.delete('quizzes');
      await db.delete('submissions');
      await db.delete('assignments');
      await db.delete('enrollments');
      await db.delete('class_schedules');
      await db.delete('offline_hubs');
      await db.delete('sections');
      await db.delete('subjects');
      await db.delete('users');
      // Reset schools to default
      await db.delete('schools');
      await db.insert('schools', {
        'id': 'sch_main',
        'name': 'AIRAMP Demonstration High School',
        'code': 'ADM-01',
        'address': 'DepEd Manila',
        'status': 'active',
        'created_at': DateTime.now().toIso8601String(),
      });
    });

    // ─────────────────────────────────────────────────────────
    // 1. Super-Admin Global Analytics Tests
    // ─────────────────────────────────────────────────────────
    group('1. Super-Admin Global Aggregations', () {
      test('Initial baseline returns 1 default school and 0 users/subjects/sections', () async {
        final stats = await helper.getSuperAdminGlobalStats();

        expect(stats['total_schools'], 1);
        expect(stats['total_admins'], 0);
        expect(stats['school_admins'], 0);
        expect(stats['super_admins'], 0);
        expect(stats['total_teachers'], 0);
        expect(stats['total_students'], 0);
        expect(stats['total_subjects'], 0);
        expect(stats['total_sections'], 0);
        expect(stats['total_hubs'], 0);
        expect(stats['total_schedules'], 0);
        expect(stats['total_users'], 0);
      });

      test('Aggregates live counts across multi-campus users, roles, subjects, and hubs', () async {
        await db.insert('schools', {
          'id': 'sch_north',
          'name': 'North Campus Academy',
          'code': 'NCA-02',
          'address': 'Quezon City',
          'status': 'active',
          'created_at': DateTime.now().toIso8601String(),
        });
        await db.insert('schools', {
          'id': 'sch_south',
          'name': 'South Campus Science HS',
          'code': 'SCS-03',
          'address': 'Alabang',
          'status': 'active',
          'created_at': DateTime.now().toIso8601String(),
        });

        await insertUser(
          id: 'SA-000-0001',
          email: 'superadmin@deped.gov.ph',
          role: 'super_admin',
          fullName: 'Super Admin Officer',
          schoolId: 'sch_main',
        );

        await insertUser(
          id: 'A-101-0001',
          email: 'admin_north@deped.gov.ph',
          role: 'admin',
          fullName: 'North Admin',
          schoolId: 'sch_north',
        );
        await insertUser(
          id: 'A-102-0001',
          email: 'admin_south@deped.gov.ph',
          role: 'admin',
          fullName: 'South Admin',
          schoolId: 'sch_south',
        );

        for (int i = 1; i <= 3; i++) {
          await insertUser(
            id: 'T-100-000$i',
            email: 'teacher$i@deped.gov.ph',
            role: 'teacher',
            fullName: 'Teacher $i',
            schoolId: i == 1 ? 'sch_main' : 'sch_north',
          );
        }

        for (int i = 1; i <= 5; i++) {
          await insertUser(
            id: 'S-100-000$i',
            email: 'student$i@deped.gov.ph',
            role: 'student',
            fullName: 'Student $i',
            schoolId: i <= 3 ? 'sch_north' : 'sch_south',
            section: i <= 3 ? '10-Einstein' : '10-Newton',
          );
        }

        await insertSubject(
          id: 101,
          name: 'General Chemistry',
          code: 'CHEM-01',
          schoolId: 'sch_north',
        );
        await insertSubject(
          id: 102,
          name: 'Physics Mechanics',
          code: 'PHYS-01',
          schoolId: 'sch_south',
        );

        await insertSection(
          id: 1,
          name: '10-Einstein',
          schoolId: 'sch_north',
          grade: 'Grade 10',
        );
        await insertSection(
          id: 2,
          name: '10-Newton',
          schoolId: 'sch_south',
          grade: 'Grade 10',
        );

        await db.insert('offline_hubs', {
          'id': 'hub_north_01',
          'hub_id': 'HUB-001',
          'hub_name': 'North Offline Sync Pod',
          'ip_address': '192.168.1.50',
          'school_id': 'sch_north',
          'created_at': DateTime.now().toIso8601String(),
        });

        await db.insert('class_schedules', {
          'id': 'sched_01',
          'school_id': 'sch_north',
          'teacher_id': 'T-100-0001',
          'teacher_name': 'Teacher 1',
          'subject_id': 101,
          'subject_name': 'General Chemistry',
          'section_name': '10-Einstein',
          'day_of_week': 'Monday',
          'start_time': '08:00',
          'end_time': '09:30',
          'created_at': DateTime.now().toIso8601String(),
        });

        final stats = await helper.getSuperAdminGlobalStats();

        expect(stats['total_schools'], 3);
        expect(stats['total_admins'], 3);
        expect(stats['super_admins'], 1);
        expect(stats['school_admins'], 2);
        expect(stats['total_teachers'], 3);
        expect(stats['total_students'], 5);
        expect(stats['total_users'], 11);
        expect(stats['total_subjects'], 2);
        expect(stats['total_sections'], 2);
        expect(stats['total_hubs'], 1);
        expect(stats['total_schedules'], 1);
      });

      test('Correctly separates school admins from super admins', () async {
        await insertUser(
          id: 'SA-000-0001',
          email: 'sa1@deped.gov.ph',
          role: 'super_admin',
          fullName: 'Super Admin One',
        );
        await insertUser(
          id: 'SA-000-0002',
          email: 'sa2@deped.gov.ph',
          role: 'super_admin',
          fullName: 'Super Admin Two',
        );
        await insertUser(
          id: 'A-101-0001',
          email: 'admin1@deped.gov.ph',
          role: 'admin',
          fullName: 'Campus Admin One',
        );

        final stats = await helper.getSuperAdminGlobalStats();

        expect(stats['total_admins'], 3);
        expect(stats['super_admins'], 2);
        expect(stats['school_admins'], 1);
      });

      test('Reflects fleet scaling across 5 school campuses', () async {
        for (int i = 1; i <= 5; i++) {
          await db.insert('schools', {
            'id': 'sch_fleet_$i',
            'name': 'Fleet Campus $i',
            'code': 'FLT-0$i',
            'address': 'District $i',
            'status': 'active',
            'created_at': DateTime.now().toIso8601String(),
          });
        }

        final stats = await helper.getSuperAdminGlobalStats();
        // 1 default sch_main + 5 fleet campuses = 6 schools
        expect(stats['total_schools'], 6);
      });

      test('Super-Admin queries normalize role case and exclude archived users consistently', () async {
        // Active students with varying case
        await insertUser(
          id: 'S-CASE-001',
          email: 'student_lower@school.edu',
          role: 'student',
          fullName: 'Student Lowercase',
          schoolId: 'sch_main',
        );
        await insertUser(
          id: 'S-CASE-002',
          email: 'student_title@school.edu',
          role: 'Student',
          fullName: 'Student Titlecase',
          schoolId: 'sch_main',
        );
        await insertUser(
          id: 'S-CASE-003',
          email: 'student_upper@school.edu',
          role: 'STUDENT',
          fullName: 'Student Uppercase',
          schoolId: 'sch_main',
        );
        // Archived student
        await insertUser(
          id: 'S-CASE-004',
          email: 'student_archived@school.edu',
          role: 'student',
          fullName: 'Student Archived',
          schoolId: 'sch_main',
          isArchived: 1,
        );

        final globalStats = await helper.getSuperAdminGlobalStats();
        expect(globalStats['total_students'], 3);

        final campusComparison = await helper.getSuperAdminCampusComparison();
        final mainCampus = campusComparison.firstWhere((c) => c['id'] == 'sch_main');
        expect(mainCampus['students'], 3);

        final trajectory = await helper.getSuperAdminEnrollmentTrajectory();
        final totalTrajectoryStudents = trajectory.isNotEmpty
            ? trajectory.last['cumulativeStudents'] as int
            : 0;
        expect(totalTrajectoryStudents, 3);
        expect(trajectory.last['attempts'], 0);
        expect(trajectory.last['avgScore'], isNull);
        expect(trajectory.last['passRate'], isNull);
      });

      test('getSuperAdminEnrollmentTrajectory computes real monthly avgScore and passRate across multiple months', () async {
        final campus = 'sch_traj_test';
        await db.insert('schools', {
          'id': campus,
          'name': 'Trajectory Campus',
          'code': 'TRJ-01',
          'created_at': '2026-09-01T00:00:00Z',
        });

        await db.insert('users', {
          'id': 'S-TRJ-01',
          'email': 'strj1@test.edu',
          'password': 'Password@123',
          'role': 'student',
          'full_name': 'Trajectory Student 1',
          'school_id': campus,
          'created_at': '2026-09-01T00:00:00Z',
        });
        await db.insert('users', {
          'id': 'S-TRJ-02',
          'email': 'strj2@test.edu',
          'password': 'Password@123',
          'role': 'student',
          'full_name': 'Trajectory Student 2',
          'school_id': campus,
          'created_at': '2026-10-01T00:00:00Z',
        });

        final subId = await insertSubject(name: 'Calculus', code: 'CALC-1', schoolId: campus);
        await db.insert('quizzes', {
          'id': 910,
          'title': 'Calc Quiz',
          'subject_id': subId,
          'teacher_id': 'T-100-0001',
          'passing_score': 75,
          'created_at': '2026-09-01T00:00:00Z',
        });

        // Sep 2026: 1 pass (80.0), 1 fail (60.0) -> avgScore 70.0, passRate 50.0
        await db.insert('quiz_attempts', {
          'quiz_id': 910,
          'subject_id': subId,
          'student_id': 'S-TRJ-01',
          'score': 80,
          'total_questions': 100,
          'percentage': 80.0,
          'is_passed': 1,
          'completed_at': '2026-09-10T10:00:00Z',
          'attempted_at': '2026-09-10T10:00:00Z',
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 910,
          'subject_id': subId,
          'student_id': 'S-TRJ-02',
          'score': 60,
          'total_questions': 100,
          'percentage': 60.0,
          'is_passed': 0,
          'completed_at': '2026-09-15T10:00:00Z',
          'attempted_at': '2026-09-15T10:00:00Z',
        });

        // Oct 2026: 2 passes (90.0, 95.0) -> avgScore 92.5, passRate 100.0
        await db.insert('quiz_attempts', {
          'quiz_id': 910,
          'subject_id': subId,
          'student_id': 'S-TRJ-01',
          'score': 90,
          'total_questions': 100,
          'percentage': 90.0,
          'is_passed': 1,
          'completed_at': '2026-10-10T10:00:00Z',
          'attempted_at': '2026-10-10T10:00:00Z',
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 910,
          'subject_id': subId,
          'student_id': 'S-TRJ-02',
          'score': 95,
          'total_questions': 100,
          'percentage': 95.0,
          'is_passed': 1,
          'completed_at': '2026-10-18T10:00:00Z',
          'attempted_at': '2026-10-18T10:00:00Z',
        });

        final trajectory2 = await helper.getSuperAdminEnrollmentTrajectory();
        expect(trajectory2.length, 2);

        final sep = trajectory2.firstWhere((t) => t['month'] == '2026-09');
        expect(sep['label'], 'Sep');
        expect(sep['attempts'], 2);
        expect(sep['avgScore'], 70.0);
        expect(sep['passRate'], 50.0);

        final oct = trajectory2.firstWhere((t) => t['month'] == '2026-10');
        expect(oct['label'], 'Oct');
        expect(oct['attempts'], 2);
        expect(oct['avgScore'], 92.5);
        expect(oct['passRate'], 100.0);
      });
    });

    // ─────────────────────────────────────────────────────────
    // 2. Campus-Admin Analytics Summary Tests
    // ─────────────────────────────────────────────────────────
    group('2. Campus-Admin Analytics Aggregations', () {
      test('Returns 0s for clean school with no users or attempts', () async {
        final summary = await helper.getAdminAnalyticsSummary(schoolId: 'sch_north');

        expect(summary['totalStudents'], 0);
        expect(summary['totalTeachers'], 0);
        expect(summary['totalEnrollments'], 0);
        expect(summary['totalAttempts'], 0);
        expect(summary['passedAttempts'], 0);
        expect(summary['passRate'], 0);
        expect(summary['avgScore'], 0);
        expect(summary['sectionDistribution'], isEmpty);
      });

      test('Calculates live pass rate, average scores, and section distributions', () async {
        final campus = 'sch_north';

        await insertUser(
          id: 'T-100-0010',
          email: 't10@north.edu',
          role: 'teacher',
          fullName: 'Teacher Ten',
          schoolId: campus,
        );
        await insertUser(
          id: 'T-100-0011',
          email: 't11@north.edu',
          role: 'teacher',
          fullName: 'Teacher Eleven',
          schoolId: campus,
        );

        await insertUser(
          id: 'S-100-0010',
          email: 's10@north.edu',
          role: 'student',
          fullName: 'Student Ten',
          schoolId: campus,
          section: '10-Einstein',
          studentType: 'regular',
        );
        await insertUser(
          id: 'S-100-0011',
          email: 's11@north.edu',
          role: 'student',
          fullName: 'Student Eleven',
          schoolId: campus,
          section: '10-Einstein',
          studentType: 'regular',
        );
        await insertUser(
          id: 'S-100-0012',
          email: 's12@north.edu',
          role: 'student',
          fullName: 'Student Twelve',
          schoolId: campus,
          section: '10-Curie',
          studentType: 'regular',
        );
        await insertUser(
          id: 'S-100-0013',
          email: 's13@north.edu',
          role: 'student',
          fullName: 'Student Thirteen',
          schoolId: campus,
          section: '10-Curie',
          studentType: 'transferee',
        );

        final subjectId = await insertSubject(
          id: 501,
          name: 'Biology 1',
          code: 'BIO-01',
          schoolId: campus,
          teacherId: 'T-100-0010',
        );

        await db.insert('quizzes', {
          'id': 1,
          'title': 'Biology Unit Assessment',
          'subject_id': subjectId,
          'teacher_id': 'T-100-0010',
          'time_limit_minutes': 30,
          'passing_score': 75,
          'created_at': DateTime.now().toIso8601String(),
        });

        for (final sId in ['S-100-0010', 'S-100-0011', 'S-100-0012', 'S-100-0013']) {
          await db.insert('enrollments', {
            'student_id': sId,
            'subject_id': subjectId,
            'enrolled_at': DateTime.now().toIso8601String(),
          });
        }

        // Scores = 90 (pass), 80 (pass), 70 (fail), 60 (fail) -> avg = 75, passRate = 50%
        await db.insert('quiz_attempts', {
          'quiz_id': 1,
          'subject_id': subjectId,
          'student_id': 'S-100-0010',
          'score': 9,
          'total_questions': 10,
          'percentage': 90.0,
          'is_passed': 1,
          'attempted_at': DateTime.now().toIso8601String(),
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 1,
          'subject_id': subjectId,
          'student_id': 'S-100-0011',
          'score': 8,
          'total_questions': 10,
          'percentage': 80.0,
          'is_passed': 1,
          'attempted_at': DateTime.now().toIso8601String(),
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 1,
          'subject_id': subjectId,
          'student_id': 'S-100-0012',
          'score': 7,
          'total_questions': 10,
          'percentage': 70.0,
          'is_passed': 0,
          'attempted_at': DateTime.now().toIso8601String(),
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 1,
          'subject_id': subjectId,
          'student_id': 'S-100-0013',
          'score': 6,
          'total_questions': 10,
          'percentage': 60.0,
          'is_passed': 0,
          'attempted_at': DateTime.now().toIso8601String(),
        });

        final summary = await helper.getAdminAnalyticsSummary(schoolId: campus);

        expect(summary['totalStudents'], 4);
        expect(summary['totalTeachers'], 2);
        expect(summary['totalEnrollments'], 4);
        expect(summary['totalAttempts'], 4);
        expect(summary['passedAttempts'], 2);
        expect(summary['passRate'], 50);
        expect(summary['avgScore'], 75);

        final sections = summary['sectionDistribution'] as List<Map<String, dynamic>>;
        expect(sections.length, 2);
        final einstein = sections.firstWhere((s) => s['section'] == '10-Einstein');
        expect(einstein['count'], 2);
        final curie = sections.firstWhere((s) => s['section'] == '10-Curie');
        expect(curie['count'], 2);
      });

      test('Enforces campus multi-tenancy isolation (sch_north vs sch_south)', () async {
        await insertUser(
          id: 'S-100-0020',
          email: 's20@north.edu',
          role: 'student',
          fullName: 'Student North',
          schoolId: 'sch_north',
        );
        await insertUser(
          id: 'S-100-0030',
          email: 's30@south.edu',
          role: 'student',
          fullName: 'Student South',
          schoolId: 'sch_south',
        );

        final northSummary = await helper.getAdminAnalyticsSummary(schoolId: 'sch_north');
        final southSummary = await helper.getAdminAnalyticsSummary(schoolId: 'sch_south');

        expect(northSummary['totalStudents'], 1);
        expect(southSummary['totalStudents'], 1);
      });

      test('Boundary: 100% pass rate when all attempts pass', () async {
        final campus = 'sch_perfect';
        await insertUser(
          id: 'S-100-0091',
          email: 'p1@school.edu',
          role: 'student',
          fullName: 'Perfect Student 1',
          schoolId: campus,
        );
        await insertUser(
          id: 'S-100-0092',
          email: 'p2@school.edu',
          role: 'student',
          fullName: 'Perfect Student 2',
        );

        final subId = await insertSubject(
          id: 502,
          name: 'Advanced Physics',
          code: 'PHYS-99',
          schoolId: campus,
        );

        await db.insert('quizzes', {
          'id': 2,
          'title': 'Perfect Score Quiz',
          'subject_id': subId,
          'teacher_id': 'T-100-0001',
          'passing_score': 70,
          'created_at': DateTime.now().toIso8601String(),
        });

        await db.insert('enrollments', {
          'student_id': 'S-100-0091',
          'subject_id': subId,
          'enrolled_at': DateTime.now().toIso8601String(),
        });

        await db.insert('quiz_attempts', {
          'quiz_id': 2,
          'subject_id': subId,
          'student_id': 'S-100-0091',
          'score': 100,
          'total_questions': 100,
          'percentage': 100.0,
          'is_passed': 1,
          'attempted_at': DateTime.now().toIso8601String(),
        });

        final summary = await helper.getAdminAnalyticsSummary(schoolId: campus);
        expect(summary['totalAttempts'], 1);
        expect(summary['passedAttempts'], 1);
        expect(summary['passRate'], 100);
        expect(summary['avgScore'], 100);
      });

      test('Filters quiz attempts by timeframe (7days vs older attempts)', () async {
        final campus = 'sch_time_test';
        final studentId = 'S-100-0040';

        await insertUser(
          id: studentId,
          email: 'time_student@school.edu',
          role: 'student',
          fullName: 'Time Traveler',
          schoolId: campus,
        );

        final subId = await insertSubject(
          id: 503,
          name: 'History',
          code: 'HIST-01',
          schoolId: campus,
        );

        await db.insert('quizzes', {
          'id': 3,
          'title': 'Era Quiz',
          'subject_id': subId,
          'teacher_id': 'T-100-0001',
          'passing_score': 70,
          'created_at': DateTime.now().toIso8601String(),
        });

        await db.insert('enrollments', {
          'student_id': studentId,
          'subject_id': subId,
          'enrolled_at': DateTime.now().toIso8601String(),
        });

        // 1 attempt 2 days ago (recent)
        final twoDaysAgo = DateTime.now().subtract(const Duration(days: 2)).toIso8601String();
        // 1 attempt 40 days ago (old)
        final fortyDaysAgo = DateTime.now().subtract(const Duration(days: 40)).toIso8601String();

        await db.insert('quiz_attempts', {
          'quiz_id': 3,
          'subject_id': subId,
          'student_id': studentId,
          'score': 90,
          'total_questions': 100,
          'percentage': 90.0,
          'is_passed': 1,
          'attempted_at': twoDaysAgo,
        });

        await db.insert('quiz_attempts', {
          'quiz_id': 3,
          'subject_id': subId,
          'student_id': studentId,
          'score': 60,
          'total_questions': 100,
          'percentage': 60.0,
          'is_passed': 0,
          'attempted_at': fortyDaysAgo,
        });

        final recentSummary = await helper.getAdminAnalyticsSummary(schoolId: campus, timeframe: '7days');
        expect(recentSummary['totalAttempts'], 1);
        expect(recentSummary['avgScore'], 90);

        final allTimeSummary = await helper.getAdminAnalyticsSummary(schoolId: campus);
        expect(allTimeSummary['totalAttempts'], 2);
        expect(allTimeSummary['avgScore'], 75); // (90 + 60) / 2
      });

      test('getAdminAnalyticsSummary builds real monthlyAttempts with avgScore, passRate, and label for single and multi-month data', () async {
        final campus = 'sch_monthly_test';
        await insertUser(
          id: 'S-MON-01',
          email: 'mon1@school.edu',
          role: 'student',
          fullName: 'Month Student 1',
          schoolId: campus,
        );

        final subId = await insertSubject(
          id: 504,
          name: 'Physics',
          code: 'PHY-01',
          schoolId: campus,
        );

        await db.insert('quizzes', {
          'id': 4,
          'title': 'Monthly Physics Quiz',
          'subject_id': subId,
          'teacher_id': 'T-100-0001',
          'passing_score': 75,
          'created_at': '2026-08-01T00:00:00Z',
        });

        await db.insert('enrollments', {
          'student_id': 'S-MON-01',
          'subject_id': subId,
          'enrolled_at': '2026-08-01T00:00:00Z',
        });

        // Single-month: 2026-08 -> 1 attempt at 70.0 (fail)
        await db.insert('quiz_attempts', {
          'quiz_id': 4,
          'subject_id': subId,
          'student_id': 'S-MON-01',
          'score': 70,
          'total_questions': 100,
          'percentage': 70.0,
          'is_passed': 0,
          'completed_at': '2026-08-15T10:00:00Z',
          'attempted_at': '2026-08-15T10:00:00Z',
        });

        final singleMonthSummary = await helper.getAdminAnalyticsSummary(schoolId: campus);
        final singleMonthly = singleMonthSummary['monthlyAttempts'] as List<Map<String, dynamic>>;
        expect(singleMonthly.length, 1);
        expect(singleMonthly.first['month'], '2026-08');
        expect(singleMonthly.first['label'], 'Aug');
        expect(singleMonthly.first['count'], 1);
        expect(singleMonthly.first['avgScore'], 70.0);
        expect(singleMonthly.first['passRate'], 0.0);

        // Add second month: 2026-09 -> 2 attempts (80.0 pass, 90.0 pass)
        await db.insert('quiz_attempts', {
          'quiz_id': 4,
          'subject_id': subId,
          'student_id': 'S-MON-01',
          'score': 80,
          'total_questions': 100,
          'percentage': 80.0,
          'is_passed': 1,
          'completed_at': '2026-09-05T10:00:00Z',
          'attempted_at': '2026-09-05T10:00:00Z',
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 4,
          'subject_id': subId,
          'student_id': 'S-MON-01',
          'score': 90,
          'total_questions': 100,
          'percentage': 90.0,
          'is_passed': 1,
          'completed_at': '2026-09-20T10:00:00Z',
          'attempted_at': '2026-09-20T10:00:00Z',
        });

        final multiMonthSummary = await helper.getAdminAnalyticsSummary(schoolId: campus);
        final multiMonthly = multiMonthSummary['monthlyAttempts'] as List<Map<String, dynamic>>;
        expect(multiMonthly.length, 2);
        expect(multiMonthly[0]['month'], '2026-08');
        expect(multiMonthly[0]['label'], 'Aug');
        expect(multiMonthly[1]['month'], '2026-09');
        expect(multiMonthly[1]['label'], 'Sep');
        expect(multiMonthly[1]['count'], 2);
        expect(multiMonthly[1]['avgScore'], 85.0);
        expect(multiMonthly[1]['passRate'], 100.0);
      });
    });

    // ─────────────────────────────────────────────────────────
    // 3. Teacher Dashboard Analytics Tests
    // ─────────────────────────────────────────────────────────
    group('3. Teacher Dashboard Live Aggregations', () {
      test('Returns 0s and empty lists when teacher has no attempts or students', () async {
        final teacherId = 'T-100-0050';
        await insertUser(
          id: teacherId,
          email: 'teacher50@deped.gov.ph',
          role: 'teacher',
          fullName: 'Teacher Fifty',
        );

        final stats = await helper.getTeacherDashboardStats(teacherId);

        expect(stats['totalSubjects'], 0);
        expect(stats['totalStudents'], 0);
        expect(stats['totalAttempts'], 0);
        expect(stats['passedAttempts'], 0);
        expect(stats['passRate'], 0);
        expect(stats['avgScore'], 0);
        expect(stats['atRiskStudents'], isEmpty);
        expect(stats['recentAttempts'], isEmpty);
      });

      test('Aggregates live teacher class performance, pass rate, score bands, and at-risk detection', () async {
        final teacherId = 'T-100-0051';
        await insertUser(
          id: teacherId,
          email: 'teacher51@deped.gov.ph',
          role: 'teacher',
          fullName: 'Prof. Rosalind Franklin',
        );

        final subjectId = await insertSubject(
          name: 'Genetics & Molecular Biology',
          code: 'BIO-301',
          teacherId: teacherId,
        );

        final studentA = 'S-100-0051';
        final studentB = 'S-100-0052';
        final studentC = 'S-100-0053';

        await insertUser(
          id: studentA,
          email: 'sa@school.edu',
          role: 'student',
          fullName: 'Alice Santos',
          section: '10-Diamond',
        );
        await insertUser(
          id: studentB,
          email: 'sb@school.edu',
          role: 'student',
          fullName: 'Brian Reyes',
          section: '10-Diamond',
        );
        await insertUser(
          id: studentC,
          email: 'sc@school.edu',
          role: 'student',
          fullName: 'Charlie Dizon',
          section: '10-Emerald',
        );

        for (final sId in [studentA, studentB, studentC]) {
          await db.insert('enrollments', {
            'student_id': sId,
            'subject_id': subjectId,
            'enrolled_at': DateTime.now().toIso8601String(),
          });
        }

        await db.insert('quiz_attempts', {
          'quiz_id': 10,
          'subject_id': subjectId,
          'student_id': studentA,
          'score': 19,
          'total_questions': 20,
          'percentage': 95.0,
          'is_passed': 1,
          'attempted_at': '2026-11-20T10:00:00Z',
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 10,
          'subject_id': subjectId,
          'student_id': studentB,
          'score': 15,
          'total_questions': 20,
          'percentage': 78.0,
          'is_passed': 1,
          'attempted_at': '2026-11-21T11:00:00Z',
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 10,
          'subject_id': subjectId,
          'student_id': studentC,
          'score': 11,
          'total_questions': 20,
          'percentage': 55.0,
          'is_passed': 0,
          'attempted_at': '2026-11-22T09:00:00Z',
        });

        final stats = await helper.getTeacherDashboardStats(teacherId);

        expect(stats['totalSubjects'], 1);
        expect(stats['totalStudents'], 3);
        expect(stats['totalAttempts'], 3);
        expect(stats['passedAttempts'], 2);
        expect(stats['passRate'], 67);
        expect(stats['avgScore'], 76);
        expect(stats['masteryCount'], 1);
        expect(stats['proficientCount'], 1);
        expect(stats['needsAttentionCount'], 1);

        final atRisk = stats['atRiskStudents'] as List<Map<String, dynamic>>;
        expect(atRisk.length, 1);
        expect(atRisk.first['id'], studentC);
        expect(atRisk.first['name'], 'Charlie Dizon');
        expect(atRisk.first['avgScore'], 55);

        final diamondStats = await helper.getTeacherDashboardStats(teacherId, section: '10-Diamond');
        expect(diamondStats['totalStudents'], 2);
        expect(diamondStats['totalAttempts'], 2);
        expect(diamondStats['passRate'], 100);
        expect(diamondStats['atRiskStudents'], isEmpty);
      });

      test('Filters dashboard statistics by individual student ID', () async {
        final teacherId = 'T-100-0052';
        await insertUser(
          id: teacherId,
          email: 'teacher52@deped.gov.ph',
          role: 'teacher',
          fullName: 'Prof. Marie Curie',
        );

        final subId = await insertSubject(
          name: 'Radiology',
          code: 'RAD-101',
          teacherId: teacherId,
        );

        final s1 = 'S-100-0061';
        final s2 = 'S-100-0062';

        await insertUser(id: s1, email: 's1@school.edu', role: 'student', fullName: 'Student One');
        await insertUser(id: s2, email: 's2@school.edu', role: 'student', fullName: 'Student Two');

        await db.insert('enrollments', {'student_id': s1, 'subject_id': subId, 'enrolled_at': DateTime.now().toIso8601String()});
        await db.insert('enrollments', {'student_id': s2, 'subject_id': subId, 'enrolled_at': DateTime.now().toIso8601String()});

        await db.insert('quiz_attempts', {
          'quiz_id': 11,
          'subject_id': subId,
          'student_id': s1,
          'score': 100,
          'total_questions': 100,
          'percentage': 100.0,
          'is_passed': 1,
          'attempted_at': DateTime.now().toIso8601String(),
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 11,
          'subject_id': subId,
          'student_id': s2,
          'score': 50,
          'total_questions': 100,
          'percentage': 50.0,
          'is_passed': 0,
          'attempted_at': DateTime.now().toIso8601String(),
        });

        final s1Stats = await helper.getTeacherDashboardStats(teacherId, studentId: s1);
        expect(s1Stats['totalAttempts'], 1);
        expect(s1Stats['avgScore'], 100);
        expect(s1Stats['passRate'], 100);

        final s2Stats = await helper.getTeacherDashboardStats(teacherId, studentId: s2);
        expect(s2Stats['totalAttempts'], 1);
        expect(s2Stats['avgScore'], 50);
        expect(s2Stats['passRate'], 0);
      });

      test('Filtering teacher dashboard by empty section returns 0s and empty lists without cross-section data leak', () async {
        final teacherId = 'T-100-0077';
        await insertUser(
          id: teacherId,
          email: 'teacher77@deped.gov.ph',
          role: 'teacher',
          fullName: 'Prof. Katherine Johnson',
          schoolId: 'sch_main',
        );

        final subjectId = await insertSubject(
          name: 'Orbital Mechanics',
          code: 'AERO-401',
          teacherId: teacherId,
          schoolId: 'sch_main',
        );

        final topicId = await db.insert('topics', {
          'subject_id': subjectId,
          'title': 'Lagrange Points',
          'description': 'Orbital balance physics',
          'created_at': DateTime.now().toIso8601String(),
        });

        final loId = await db.insert('learning_outcomes', {
          'topic_id': topicId,
          'title': 'Calculate L1 Stability',
          'description': 'L1 Lagrangian mechanics',
          'created_at': DateTime.now().toIso8601String(),
        });

        final quizId = await db.insert('quizzes', {
          'title': 'Orbital Mechanics Quiz 1',
          'subject_id': subjectId,
          'teacher_id': teacherId,
          'time_limit_minutes': 30,
          'passing_score': 75,
          'created_at': DateTime.now().toIso8601String(),
        });

        final studentDiamond = 'S-100-0078';
        await insertUser(
          id: studentDiamond,
          email: 'diamond_pilot@school.edu',
          role: 'student',
          fullName: 'Diamond Pilot',
          section: '10-Diamond',
          schoolId: 'sch_main',
        );

        await db.insert('enrollments', {
          'student_id': studentDiamond,
          'subject_id': subjectId,
          'enrolled_at': DateTime.now().toIso8601String(),
        });

        await db.insert('quiz_attempts', {
          'quiz_id': quizId,
          'subject_id': subjectId,
          'student_id': studentDiamond,
          'lo_id': loId,
          'score': 95,
          'total_questions': 100,
          'percentage': 95.0,
          'is_passed': 1,
          'attempted_at': '2026-11-20T10:00:00Z',
        });

        await db.insert('quiz_assignments', {
          'quiz_id': quizId,
          'student_id': studentDiamond,
          'assigned_at': DateTime.now().toIso8601String(),
          'status': 'completed',
          'score': 95,
          'total_questions': 100,
          'percentage': 95.0,
          'completed_at': DateTime.now().toIso8601String(),
        });

        // 1. Filter by empty section '10-Emerald' with 0 enrolled students
        final emptySectionStats = await helper.getTeacherDashboardStats(
          teacherId,
          section: '10-Emerald',
        );

        expect(emptySectionStats['totalSubjects'], 1);
        expect(emptySectionStats['totalStudents'], 0);
        expect(emptySectionStats['totalAttempts'], 0);
        expect(emptySectionStats['passedAttempts'], 0);
        expect(emptySectionStats['passRate'], 0);
        expect(emptySectionStats['avgScore'], 0);
        expect(emptySectionStats['masteryCount'], 0);
        expect(emptySectionStats['proficientCount'], 0);
        expect(emptySectionStats['needsAttentionCount'], 0);
        expect(emptySectionStats['atRiskStudents'], isEmpty);
        expect(emptySectionStats['recentAttempts'], isEmpty);
        expect(emptySectionStats['classAssessmentTrajectory'], isEmpty);
        expect(emptySectionStats['topicMastery'], isEmpty);
        expect(emptySectionStats['turnInRate'], 0);
        expect(emptySectionStats['turnInSubmitted'], 0);

        // 2. Filter by populated section '10-Diamond'
        final diamondStats = await helper.getTeacherDashboardStats(
          teacherId,
          section: '10-Diamond',
        );

        expect(diamondStats['totalSubjects'], 1);
        expect(diamondStats['totalStudents'], 1);
        expect(diamondStats['totalAttempts'], 1);
        expect(diamondStats['passedAttempts'], 1);
        expect(diamondStats['passRate'], 100);
        expect(diamondStats['avgScore'], 95);
        expect(diamondStats['masteryCount'], 1);
        expect(diamondStats['atRiskStudents'], isEmpty);
        expect(diamondStats['topicMastery'], isNotEmpty);
        expect((diamondStats['topicMastery'] as List).first['label'], 'Lagrange Points');
        expect(diamondStats['turnInRate'], 100);
      });

      test('Teacher dashboard student count fallback strictly isolates campuses for shared section names', () async {
        final teacherNorth = 'T-100-0088';
        await insertUser(
          id: teacherNorth,
          email: 'teacher_north@deped.gov.ph',
          role: 'teacher',
          fullName: 'North Teacher',
          schoolId: 'sch_north',
        );

        final subjectNorth = await insertSubject(
          name: 'Robotics North',
          code: 'ROB-101',
          teacherId: teacherNorth,
          schoolId: 'sch_north',
        );

        // Handled section recorded in sections table
        await insertSection(
          name: '10-Einstein',
          schoolId: 'sch_north',
        );

        // Schedule mapping teacher to 10-Einstein
        await db.insert('class_schedules', {
          'id': 'sched_north_01',
          'school_id': 'sch_north',
          'teacher_id': teacherNorth,
          'teacher_name': 'North Teacher',
          'subject_id': subjectNorth,
          'subject_name': 'Robotics North',
          'section_name': '10-Einstein',
          'day_of_week': 'Monday',
          'start_time': '08:00',
          'end_time': '09:00',
          'created_at': DateTime.now().toIso8601String(),
        });

        // Student 1 in sch_north with section 10-Einstein
        await insertUser(
          id: 'S-NORTH-001',
          email: 'student_north@school.edu',
          role: 'student',
          fullName: 'North Student',
          schoolId: 'sch_north',
          section: '10-Einstein',
        );

        // Student 2 in foreign campus sch_south with identical section name 10-Einstein
        await insertUser(
          id: 'S-SOUTH-001',
          email: 'student_south@school.edu',
          role: 'student',
          fullName: 'South Student',
          schoolId: 'sch_south',
          section: '10-Einstein',
        );

        // Enrollments table is left empty to trigger the handled-section fallback
        final stats = await helper.getTeacherDashboardStats(teacherNorth);

        // Must count only the student from sch_north, NOT the foreign campus student
        expect(stats['totalStudents'], 1);
      });
    });

    // ─────────────────────────────────────────────────────────
    // 4. Student Four-Tier Analytics Tests
    // ─────────────────────────────────────────────────────────
    group('4. Student Four-Tier Live Analytics', () {
      test('Returns clean baseline for new student with zero attempts', () async {
        final studentId = 'S-100-0080';
        await insertUser(
          id: studentId,
          email: 'student80@school.edu',
          role: 'student',
          fullName: 'New Student Zero',
        );

        final analytics = await helper.getStudentFourTierAnalytics(studentId);

        expect(analytics['totalAttempts'], 0);
        expect(analytics['passedAttempts'], 0);
        expect(analytics['passRate'], 0);
        expect(analytics['avgScore'], 0);
        expect(analytics['totalSubmissions'], 0);
        expect(analytics['avgSubmissionScore'], 0);
        expect(analytics['riskLevel'], 'No Data');
        expect(analytics['gradeLetter'], 'N/A');

        final blooms = analytics['bloomsProfile'] as List<Map<String, dynamic>>;
        expect(blooms.length, 6);
        for (final dim in blooms) {
          expect(dim['value'], 0.0);
        }
      });

      test('Does not apply artificial 10.0 floor to bloomsProfile when quiz score is 0%', () async {
        final studentId = 'S-100-0080Z';
        await insertUser(
          id: studentId,
          email: 'student80z@school.edu',
          role: 'student',
          fullName: 'Zero Score Student',
        );
        final subId = await insertSubject(name: 'Algebra', code: 'ALG-1');
        await db.insert('enrollments', {
          'student_id': studentId,
          'subject_id': subId,
          'enrolled_at': DateTime.now().toIso8601String(),
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 999,
          'subject_id': subId,
          'student_id': studentId,
          'percentage': 0.0,
          'is_passed': 0,
          'completed_at': '2026-11-01T10:00:00Z',
          'attempted_at': '2026-11-01T10:00:00Z',
          'score': 0,
          'total_questions': 10,
        });

        final analytics = await helper.getStudentFourTierAnalytics(studentId);
        expect(analytics['riskLevel'], 'Elevated Risk');
        final blooms = analytics['bloomsProfile'] as List<Map<String, dynamic>>;
        for (final dim in blooms) {
          expect(dim['value'], 0.0);
        }
      });

      test('Calculates live cognitive diagnostics, attainment, and trajectory from attempts and submissions', () async {
        final studentId = 'S-100-0081';
        await insertUser(
          id: studentId,
          email: 'student81@school.edu',
          role: 'student',
          fullName: 'Maria Clara',
          section: '11-STEM-A',
        );

        final subMath = await insertSubject(
          name: 'Pre-Calculus',
          code: 'MATH-11',
        );
        final subScience = await insertSubject(
          name: 'Earth & Life Science',
          code: 'SCI-11',
        );

        await db.insert('enrollments', {
          'student_id': studentId,
          'subject_id': subMath,
          'enrolled_at': DateTime.now().toIso8601String(),
        });
        await db.insert('enrollments', {
          'student_id': studentId,
          'subject_id': subScience,
          'enrolled_at': DateTime.now().toIso8601String(),
        });

        await db.insert('quiz_attempts', {
          'quiz_id': 101,
          'subject_id': subMath,
          'student_id': studentId,
          'percentage': 80.0,
          'is_passed': 1,
          'completed_at': '2026-11-01T10:00:00Z',
          'attempted_at': '2026-11-01T10:00:00Z',
          'score': 8,
          'total_questions': 10,
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 102,
          'subject_id': subMath,
          'student_id': studentId,
          'percentage': 85.0,
          'is_passed': 1,
          'completed_at': '2026-11-08T10:00:00Z',
          'attempted_at': '2026-11-08T10:00:00Z',
          'score': 17,
          'total_questions': 20,
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 103,
          'subject_id': subMath,
          'student_id': studentId,
          'percentage': 90.0,
          'is_passed': 1,
          'completed_at': '2026-11-15T10:00:00Z',
          'attempted_at': '2026-11-15T10:00:00Z',
          'score': 18,
          'total_questions': 20,
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 104,
          'subject_id': subScience,
          'student_id': studentId,
          'percentage': 60.0,
          'is_passed': 0,
          'completed_at': '2026-11-20T10:00:00Z',
          'attempted_at': '2026-11-20T10:00:00Z',
          'score': 6,
          'total_questions': 10,
        });

        final assign1 = await db.insert('assignments', {
          'title': 'Problem Set 1',
          'subject_id': subMath,
          'teacher_id': 'T-100-0001',
          'total_points': 50,
          'max_points': 50,
          'created_at': DateTime.now().toIso8601String(),
        });
        final assign2 = await db.insert('assignments', {
          'title': 'Lab Report 1',
          'subject_id': subScience,
          'teacher_id': 'T-100-0001',
          'total_points': 100,
          'max_points': 100,
          'created_at': DateTime.now().toIso8601String(),
        });

        await db.insert('submissions', {
          'assignment_id': assign1,
          'student_id': studentId,
          'score': 45.0,
          'grade': 45.0,
          'is_late': 0,
          'submitted_at': DateTime.now().toIso8601String(),
        });
        await db.insert('submissions', {
          'assignment_id': assign2,
          'student_id': studentId,
          'score': 80.0,
          'grade': 80.0,
          'is_late': 1,
          'submitted_at': DateTime.now().toIso8601String(),
        });

        final analytics = await helper.getStudentFourTierAnalytics(studentId);

        expect(analytics['activeCourses'], 2);
        expect(analytics['totalAttempts'], 4);
        expect(analytics['passedAttempts'], 3);
        expect(analytics['passRate'], 75);
        expect(analytics['avgScore'], 79);

        expect(analytics['totalSubmissions'], 2);
        expect(analytics['onTimeSubmissions'], 1);
        expect(analytics['lateSubmissions'], 1);
        expect(analytics['avgSubmissionScore'], 85);

        // Projected = (79 * 0.6) + (85 * 0.4) = 47.4 + 34 = 81.4 -> 81
        expect(analytics['projectedScore'], 81);
        expect(analytics['gradeLetter'], 'B');

        expect(analytics['weakestSubject'], isNotNull);
        expect(analytics['weakestSubject']['id'], subScience);
        expect(analytics['weakestSubject']['avgScore'], 60);

        expect(analytics['strongestSubject'], isNotNull);
        expect(analytics['strongestSubject']['id'], subMath);
        expect(analytics['strongestSubject']['avgScore'], 85);

        final trajectory = analytics['trajectoryPoints'] as List<Map<String, dynamic>>;
        expect(trajectory.length, 4);
        expect(trajectory[0]['value'], 80.0);
        expect(trajectory[1]['value'], 85.0);
        expect(trajectory[2]['value'], 90.0);
        expect(trajectory[3]['value'], 60.0);
      });

      test('Assigns correct grade letter and risk levels based on projected performance', () async {
        final highStudent = 'S-100-0082';
        await insertUser(id: highStudent, email: 'high@school.edu', role: 'student', fullName: 'High Performer');
        final lowStudent = 'S-100-0083';
        await insertUser(id: lowStudent, email: 'low@school.edu', role: 'student', fullName: 'Low Performer');

        final subId = await insertSubject(name: 'Literature', code: 'LIT-101');
        await db.insert('enrollments', {'student_id': highStudent, 'subject_id': subId, 'enrolled_at': DateTime.now().toIso8601String()});
        await db.insert('enrollments', {'student_id': lowStudent, 'subject_id': subId, 'enrolled_at': DateTime.now().toIso8601String()});

        // High student: 96%
        await db.insert('quiz_attempts', {
          'quiz_id': 201,
          'subject_id': subId,
          'student_id': highStudent,
          'percentage': 96.0,
          'is_passed': 1,
          'completed_at': DateTime.now().toIso8601String(),
          'attempted_at': DateTime.now().toIso8601String(),
          'score': 96,
          'total_questions': 100,
        });

        // Low student: 52%
        await db.insert('quiz_attempts', {
          'quiz_id': 201,
          'subject_id': subId,
          'student_id': lowStudent,
          'percentage': 52.0,
          'is_passed': 0,
          'completed_at': DateTime.now().toIso8601String(),
          'attempted_at': DateTime.now().toIso8601String(),
          'score': 52,
          'total_questions': 100,
        });

        final highAnalytics = await helper.getStudentFourTierAnalytics(highStudent);
        expect(highAnalytics['gradeLetter'], 'A');
        expect(highAnalytics['riskLevel'], 'Low Risk');

        final lowAnalytics = await helper.getStudentFourTierAnalytics(lowStudent);
        expect(lowAnalytics['gradeLetter'], 'F');
        expect(lowAnalytics['riskLevel'], 'Elevated Risk');
      });

      test('Student Four-Tier Analytics fallback isolates campuses when student is unenrolled', () async {
        final studentSouth = 'S-200-0099';
        await insertUser(
          id: studentSouth,
          email: 'south_learner@school.edu',
          role: 'student',
          fullName: 'South Learner',
          schoolId: 'sch_south',
        );

        // Subjects in North campus
        await insertSubject(
          id: 501,
          name: 'North Robotics',
          code: 'NROB',
          schoolId: 'sch_north',
        );
        await insertSubject(
          id: 502,
          name: 'North Chemistry',
          code: 'NCHEM',
          schoolId: 'sch_north',
        );

        // Subject in South campus
        await insertSubject(
          id: 503,
          name: 'South History',
          code: 'SHIST',
          schoolId: 'sch_south',
        );

        final southAnalytics = await helper.getStudentFourTierAnalytics(studentSouth);

        // Fallback must only include the subject from sch_south, zero from sch_north
        expect(southAnalytics['activeCourses'], 1);
        final attainments = southAnalytics['subjectAttainments'] as List<Map<String, dynamic>>;
        expect(attainments.length, 1);
        expect(attainments.first['name'], 'South History');
        expect(attainments.first['id'], 503);
      });
    });

    // ─────────────────────────────────────────────────────────
    // 5. Tier 4 End-to-End Multi-Role Real-World Application Scenarios
    // ─────────────────────────────────────────────────────────
    group('5. Real-World Application Scenarios (Tier 4)', () {
      test('Scenario 1: New Academic Term Deployment zero-state across all 4 roles', () async {
        // Newly initialized school with 1 super admin, 1 campus admin, 1 teacher, 1 student
        // Zero quizzes taken yet.
        final sAdminId = 'SA-000-0099';
        final cAdminId = 'A-101-0099';
        final teacherId = 'T-100-0099';
        final studentId = 'S-100-0099';
        final termCampus = 'sch_term_kickoff';

        await db.insert('schools', {
          'id': termCampus,
          'name': 'Rizal High School',
          'code': 'RHS-01',
          'address': 'Pasig City',
          'status': 'active',
          'created_at': DateTime.now().toIso8601String(),
        });

        await insertUser(id: sAdminId, email: 'sa_term@deped.gov.ph', role: 'super_admin', fullName: 'Fleet Director');
        await insertUser(id: cAdminId, email: 'ca_term@deped.gov.ph', role: 'admin', fullName: 'Principal Reyes', schoolId: termCampus);
        await insertUser(id: teacherId, email: 'tch_term@deped.gov.ph', role: 'teacher', fullName: 'Sir Juan', schoolId: termCampus);
        await insertUser(id: studentId, email: 'std_term@deped.gov.ph', role: 'student', fullName: 'Jose Protacio', schoolId: termCampus);

        // 1. Super Admin sees clean global stats
        final superStats = await helper.getSuperAdminGlobalStats();
        expect(superStats['total_schools'], 2); // default sch_main + termCampus
        expect(superStats['total_users'], 4);

        // 2. Campus Admin sees zero-state metrics
        final campusStats = await helper.getAdminAnalyticsSummary(schoolId: termCampus);
        expect(campusStats['totalStudents'], 1);
        expect(campusStats['totalTeachers'], 1);
        expect(campusStats['totalAttempts'], 0);
        expect(campusStats['passRate'], 0);
        expect(campusStats['avgScore'], 0);

        // 3. Teacher sees clean zero-state
        final teacherStats = await helper.getTeacherDashboardStats(teacherId);
        expect(teacherStats['totalAttempts'], 0);
        expect(teacherStats['passRate'], 0);
        expect(teacherStats['atRiskStudents'], isEmpty);

        // 4. Student sees clean baseline
        final studentStats = await helper.getStudentFourTierAnalytics(studentId);
        expect(studentStats['totalAttempts'], 0);
        expect(studentStats['avgScore'], 0);
        expect(studentStats['totalSubmissions'], 0);
        expect(studentStats['riskLevel'], 'No Data');
        expect(studentStats['gradeLetter'], 'N/A');
      });

      test('Scenario 2: Multi-Campus Quarter live assessment aggregation and scoping', () async {
        final campusA = 'sch_campus_alpha';
        final campusB = 'sch_campus_beta';

        await db.insert('schools', {'id': campusA, 'name': 'Campus Alpha', 'code': 'ALP-01', 'created_at': DateTime.now().toIso8601String()});
        await db.insert('schools', {'id': campusB, 'name': 'Campus Beta', 'code': 'BET-02', 'created_at': DateTime.now().toIso8601String()});

        // 2 students in Alpha, 2 in Beta
        await insertUser(id: 'S-101-0001', email: 'a1@alpha.edu', role: 'student', schoolId: campusA, section: 'Alpha-1');
        await insertUser(id: 'S-101-0002', email: 'a2@alpha.edu', role: 'student', schoolId: campusA, section: 'Alpha-1');
        await insertUser(id: 'S-102-0001', email: 'b1@beta.edu', role: 'student', schoolId: campusB, section: 'Beta-1');
        await insertUser(id: 'S-102-0002', email: 'b2@beta.edu', role: 'student', schoolId: campusB, section: 'Beta-1');

        final subA = await insertSubject(id: 601, name: 'Alpha Math', code: 'AM-1', schoolId: campusA);
        final subB = await insertSubject(id: 602, name: 'Beta Math', code: 'BM-1', schoolId: campusB);

        await db.insert('quizzes', {'id': 61, 'title': 'Alpha Quiz', 'subject_id': subA, 'teacher_id': 'T-1', 'passing_score': 75, 'created_at': DateTime.now().toIso8601String()});
        await db.insert('quizzes', {'id': 62, 'title': 'Beta Quiz', 'subject_id': subB, 'teacher_id': 'T-2', 'passing_score': 75, 'created_at': DateTime.now().toIso8601String()});

        await db.insert('enrollments', {'student_id': 'S-101-0001', 'subject_id': subA, 'enrolled_at': DateTime.now().toIso8601String()});
        await db.insert('enrollments', {'student_id': 'S-101-0002', 'subject_id': subA, 'enrolled_at': DateTime.now().toIso8601String()});
        await db.insert('enrollments', {'student_id': 'S-102-0001', 'subject_id': subB, 'enrolled_at': DateTime.now().toIso8601String()});
        await db.insert('enrollments', {'student_id': 'S-102-0002', 'subject_id': subB, 'enrolled_at': DateTime.now().toIso8601String()});

        // Alpha students: 90% and 80% (avg = 85%, passRate = 100%)
        await db.insert('quiz_attempts', {'quiz_id': 61, 'subject_id': subA, 'student_id': 'S-101-0001', 'percentage': 90.0, 'is_passed': 1, 'score': 90, 'total_questions': 100, 'attempted_at': DateTime.now().toIso8601String()});
        await db.insert('quiz_attempts', {'quiz_id': 61, 'subject_id': subA, 'student_id': 'S-101-0002', 'percentage': 80.0, 'is_passed': 1, 'score': 80, 'total_questions': 100, 'attempted_at': DateTime.now().toIso8601String()});

        // Beta students: 60% and 50% (avg = 55%, passRate = 0%)
        await db.insert('quiz_attempts', {'quiz_id': 62, 'subject_id': subB, 'student_id': 'S-102-0001', 'percentage': 60.0, 'is_passed': 0, 'score': 60, 'total_questions': 100, 'attempted_at': DateTime.now().toIso8601String()});
        await db.insert('quiz_attempts', {'quiz_id': 62, 'subject_id': subB, 'student_id': 'S-102-0002', 'percentage': 50.0, 'is_passed': 0, 'score': 50, 'total_questions': 100, 'attempted_at': DateTime.now().toIso8601String()});

        // Validate Alpha summary: only reflects Alpha data
        final alphaStats = await helper.getAdminAnalyticsSummary(schoolId: campusA);
        expect(alphaStats['totalStudents'], 2);
        expect(alphaStats['totalAttempts'], 2);
        expect(alphaStats['passRate'], 100);
        expect(alphaStats['avgScore'], 85);

        // Validate Beta summary: only reflects Beta data
        final betaStats = await helper.getAdminAnalyticsSummary(schoolId: campusB);
        expect(betaStats['totalStudents'], 2);
        expect(betaStats['totalAttempts'], 2);
        expect(betaStats['passRate'], 0);
        expect(betaStats['avgScore'], 55);
      });

      test('Scenario 3: Teacher Item Analysis & At-Risk Intervention Cycle', () async {
        final teacherId = 'T-100-0077';
        await insertUser(id: teacherId, email: 't77@deped.gov.ph', role: 'teacher', fullName: 'Mr. Science');

        final subId = await insertSubject(name: 'General Science', code: 'SCI-77', teacherId: teacherId);

        // 3 Students: High, Medium, Struggling
        final sHigh = 'S-100-0071';
        final sMed = 'S-100-0072';
        final sStruggling = 'S-100-0073';

        await insertUser(id: sHigh, email: 'sh@deped.gov.ph', role: 'student', fullName: 'High St.');
        await insertUser(id: sMed, email: 'sm@deped.gov.ph', role: 'student', fullName: 'Med St.');
        await insertUser(id: sStruggling, email: 'ss@deped.gov.ph', role: 'student', fullName: 'Struggling St.');

        for (final s in [sHigh, sMed, sStruggling]) {
          await db.insert('enrollments', {'student_id': s, 'subject_id': subId, 'enrolled_at': DateTime.now().toIso8601String()});
        }

        await db.insert('quiz_attempts', {'quiz_id': 71, 'subject_id': subId, 'student_id': sHigh, 'percentage': 92.0, 'is_passed': 1, 'score': 92, 'total_questions': 100, 'attempted_at': DateTime.now().toIso8601String()});
        await db.insert('quiz_attempts', {'quiz_id': 71, 'subject_id': subId, 'student_id': sMed, 'percentage': 82.0, 'is_passed': 1, 'score': 82, 'total_questions': 100, 'attempted_at': DateTime.now().toIso8601String()});
        await db.insert('quiz_attempts', {'quiz_id': 71, 'subject_id': subId, 'student_id': sStruggling, 'percentage': 48.0, 'is_passed': 0, 'score': 48, 'total_questions': 100, 'attempted_at': DateTime.now().toIso8601String()});

        final tStats = await helper.getTeacherDashboardStats(teacherId);

        expect(tStats['totalStudents'], 3);
        expect(tStats['totalAttempts'], 3);
        expect(tStats['passedAttempts'], 2);
        expect(tStats['passRate'], 67);
        expect(tStats['needsAttentionCount'], 1);

        // At-risk list must contain exactly the struggling student
        final atRisk = tStats['atRiskStudents'] as List<Map<String, dynamic>>;
        expect(atRisk.length, 1);
        expect(atRisk.first['id'], sStruggling);
        expect(atRisk.first['name'], 'Struggling St.');
      });

      test('Scenario 4: Student Comprehensive 4-Tier Learning Trajectory with Multiple Assessments', () async {
        final studentId = 'S-100-0095';
        await insertUser(id: studentId, email: 'trajectory_student@school.edu', role: 'student', fullName: 'Student Trajectory');

        final sub1 = await insertSubject(name: 'Computer Programming', code: 'CS-101');
        final sub2 = await insertSubject(name: 'Data Structures', code: 'CS-102');

        await db.insert('enrollments', {'student_id': studentId, 'subject_id': sub1, 'enrolled_at': DateTime.now().toIso8601String()});
        await db.insert('enrollments', {'student_id': studentId, 'subject_id': sub2, 'enrolled_at': DateTime.now().toIso8601String()});

        // Sequential attempts showing steady improvement: 70 -> 75 -> 80 -> 85 -> 90
        final scores = [70.0, 75.0, 80.0, 85.0, 90.0];
        for (int i = 0; i < scores.length; i++) {
          final dayStr = (i + 1).toString().padLeft(2, '0');
          await db.insert('quiz_attempts', {
            'quiz_id': 90 + i,
            'subject_id': sub1,
            'student_id': studentId,
            'percentage': scores[i],
            'is_passed': scores[i] >= 75 ? 1 : 0,
            'completed_at': '2026-11-${dayStr}T10:00:00Z',
            'attempted_at': '2026-11-${dayStr}T10:00:00Z',
            'score': scores[i].round(),
            'total_questions': 100,
          });
        }

        final analytics = await helper.getStudentFourTierAnalytics(studentId);

        expect(analytics['totalAttempts'], 5);
        expect(analytics['passedAttempts'], 4);
        expect(analytics['passRate'], 80); // 4 of 5
        expect(analytics['avgScore'], 80); // (70+75+80+85+90)/5 = 80

        final points = analytics['trajectoryPoints'] as List<Map<String, dynamic>>;
        expect(points.length, 5);
        expect(points[0]['value'], 70.0);
        expect(points[4]['value'], 90.0);
      });
    });

    group('6. Adversarial Hardening & Offline Resilience (Tier 5)', () {
      test('Offline syncCloudQuizzesToLocal(force: true) preserves local quizzes and attempts', () async {
        final subId = await insertSubject(name: 'Offline Resilience Subject', code: 'OFF-101', teacherId: 'T-100-0001');
        // Seed local quiz and attempt
        await db.insert('quizzes', {
          'id': 701,
          'subject_id': subId,
          'teacher_id': 'T-100-0001',
          'title': 'Offline Preservation Quiz',
          'created_at': DateTime.now().toIso8601String(),
        });
        await db.insert('quiz_attempts', {
          'quiz_id': 701,
          'subject_id': subId,
          'student_id': 'S-OFFLINE-01',
          'percentage': 95.0,
          'score': 95,
          'total_questions': 100,
          'is_passed': 1,
          'attempted_at': DateTime.now().toIso8601String(),
        });

        // Run sync with force: true in offline state (no live cloud backend)
        await helper.syncCloudQuizzesToLocal(force: true);

        // Assert local records are strictly preserved
        final quizzes = await db.query('quizzes', where: 'id = ?', whereArgs: [701]);
        final attempts = await db.query('quiz_attempts', where: 'quiz_id = ?', whereArgs: [701]);

        expect(quizzes.length, 1);
        expect(quizzes.first['title'], 'Offline Preservation Quiz');
        expect(attempts.length, 1);
        expect(attempts.first['student_id'], 'S-OFFLINE-01');
      });

      test('Offline syncCloudAssignmentsToLocal(force: true) preserves local assignments', () async {
        final subId = await insertSubject(name: 'Offline Resilience Subject 2', code: 'OFF-102', teacherId: 'T-100-0001');
        await db.insert('assignments', {
          'id': 801,
          'subject_id': subId,
          'teacher_id': 'T-100-0001',
          'title': 'Offline Preservation Assignment',
          'total_points': 100,
          'max_points': 100,
          'created_at': DateTime.now().toIso8601String(),
        });

        await helper.syncCloudAssignmentsToLocal(force: true);

        final assignments = await db.query('assignments', where: 'id = ?', whereArgs: [801]);
        expect(assignments.length, 1);
        expect(assignments.first['title'], 'Offline Preservation Assignment');
      });

      testWidgets('AnalyticsConcentricDonut renders cleanly without RenderFlex overflow at 2.0x font scaling', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 640),
                  textScaler: TextScaler.linear(2.0),
                ),
                child: Center(
                  child: SizedBox(
                    width: 340,
                    child: AnalyticsConcentricDonut(
                      outerValue: 88.0,
                      innerValue: 76.0,
                      centerValue: '82%',
                      centerLabel: 'Average Mastery Across Modules',
                      stats: const [
                        ConcentricStat(label: 'LO Mastery', value: '88%', color: Colors.teal),
                        ConcentricStat(label: 'Pass Rate', value: '76%', color: Colors.blue),
                        ConcentricStat(label: 'Assessments', value: '14', color: Colors.purple),
                        ConcentricStat(label: 'At Risk', value: '0', color: Colors.green),
                      ],
                      isDark: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('82%'), findsOneWidget);
      });

      testWidgets('AnalyticsDonutChart handles extreme long labels without RenderFlex overflow', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 480),
                  textScaler: TextScaler.linear(1.5),
                ),
                child: Center(
                  child: SizedBox(
                    width: 300,
                    child: AnalyticsDonutChart(
                      segments: const [
                        DonutSegment(label: 'Senior High School Academic Track Division Alpha Extremely Long Description', value: 45, color: Colors.blue),
                        DonutSegment(label: 'Technical Vocational Livelihood Track Division Beta Extremely Long Description', value: 35, color: Colors.green),
                        DonutSegment(label: 'Junior High School General Education Gamma Extremely Long Description', value: 20, color: Colors.amber),
                      ],
                      centerText: '100%',
                      centerSubtext: 'Total Enrollment Distribution',
                      isDark: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('AnalyticsLollipopChart handles long labels and badges without RenderFlex overflow', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 480),
                  textScaler: TextScaler.linear(1.5),
                ),
                child: Center(
                  child: SizedBox(
                    width: 300,
                    child: AnalyticsLollipopChart(
                      items: const [
                        LollipopItem(
                          label: 'Quarter 2 Comprehensive Summative Assessment In Advanced Mathematics',
                          value: 86.0,
                          color: Colors.teal,
                          badgeText: 'Mastered Competency Level A1',
                        ),
                        LollipopItem(
                          label: 'Quarter 1 Diagnostic Baseline Assessment In Integrated Natural Sciences',
                          value: 62.0,
                          color: Colors.orange,
                          badgeText: 'Needs Additional Remediation Support',
                        ),
                      ],
                      isDark: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('AnalyticsMultiLineChart handles long series names without RenderFlex overflow', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 480),
                  textScaler: TextScaler.linear(1.5),
                ),
                child: Center(
                  child: SizedBox(
                    width: 300,
                    child: AnalyticsMultiLineChart(
                      series: [
                        LineSeries(
                          name: 'Regional Division Alpha Longitudinal Academic Growth Cohort',
                          color: Colors.teal,
                          points: [
                            TrendPoint(label: 'Q1', value: 72.0),
                            TrendPoint(label: 'Q2', value: 78.0),
                            TrendPoint(label: 'Q3', value: 84.0),
                          ],
                        ),
                        LineSeries(
                          name: 'Regional Division Beta Comparative Performance Benchmark Series',
                          color: Colors.blue,
                          points: [
                            TrendPoint(label: 'Q1', value: 68.0),
                            TrendPoint(label: 'Q2', value: 74.0),
                            TrendPoint(label: 'Q3', value: 81.0),
                          ],
                        ),
                      ],
                      baselineY: 75.0,
                      baselineLabel: 'DepEd Minimum Proficiency Target Standard',
                      isDark: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('AnalyticsTrendChart shows empty state when fewer than 2 points are provided', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: AnalyticsTrendChart(
                points: [TrendPoint(label: 'Aug', value: 78.0)],
                isDark: false,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('No historical trend data'), findsOneWidget);
      });

      testWidgets('AnalyticsMultiLineChart shows empty state instead of synthetic (W1)/(W4) points on 1-point series', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: AnalyticsMultiLineChart(
                series: [
                  LineSeries(
                    name: 'Campus Growth',
                    color: Colors.teal,
                    points: [TrendPoint(label: 'Aug', value: 50.0)],
                  ),
                ],
                isDark: false,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('No historical data available for selected filter'), findsOneWidget);
        expect(find.textContaining('(W1)'), findsNothing);
        expect(find.textContaining('(W4)'), findsNothing);
      });

      testWidgets('AnalyticsRadarChart renders cleanly with long labels in narrow breakdown card (1024x768 width simulation)', (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 390,
                  child: AnalyticsRadarChart(
                    dimensions: [
                      RadarDimension(label: 'Recalling Facts', value: 88.0),
                      RadarDimension(label: 'Understanding Lessons', value: 82.0),
                      RadarDimension(label: 'Solving Problems', value: 74.0),
                      RadarDimension(label: 'Connecting Ideas', value: 68.0),
                      RadarDimension(label: 'Checking & Judging', value: 91.0),
                      RadarDimension(label: 'Creative Projects', value: 77.0),
                    ],
                    secondaryDimensions: [
                      RadarDimension(label: 'Recalling Facts', value: 75.0),
                      RadarDimension(label: 'Understanding Lessons', value: 75.0),
                      RadarDimension(label: 'Solving Problems', value: 75.0),
                      RadarDimension(label: 'Connecting Ideas', value: 75.0),
                      RadarDimension(label: 'Checking & Judging', value: 75.0),
                      RadarDimension(label: 'Creative Projects', value: 75.0),
                    ],
                    size: 210,
                    isDark: false,
                    showBreakdownList: true,
                    primaryLegend: 'My Score',
                    secondaryLegend: 'Passing Mark (75%)',
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    });
  });
}
