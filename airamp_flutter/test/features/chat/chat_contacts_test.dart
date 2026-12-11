import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:airamp_flutter/src/core/database/database_helper.dart';
import 'package:airamp_flutter/src/features/auth/application/auth_provider.dart';
import 'package:airamp_flutter/src/features/chat/application/chat_provider.dart';
import 'package:airamp_flutter/src/features/chat/presentation/chat_list_screen.dart';
import 'package:airamp_flutter/src/features/admin/presentation/subjects_mgmt_screen.dart';
import 'package:airamp_flutter/src/features/chat/presentation/new_conversation_modal.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = await DatabaseHelper().database;
    await db.delete('users', where: "(email = 'maria@test.com' OR full_name = 'Maria Lopez') AND id != 'student_1'");
    await db.insert('users', {
      'id': 'student_1',
      'email': 'maria@test.com',
      'username': 'maria.lopez',
      'password': 'Maria@123',
      'role': 'student',
      'full_name': 'Maria Lopez',
      'section': 'Grade 10 - Emerald',
      'grade': 'Grade 10',
      'school_id': 'sch_main',
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    final existingTeacher = await db.query('users', where: 'id = ?', whereArgs: ['teacher_1']);
    if (existingTeacher.isEmpty) {
      await db.insert('users', {
        'id': 'teacher_1',
        'email': 'john.reyes@deped.gov.ph',
        'username': 'john.reyes',
        'password': 'Teacher@123',
        'role': 'teacher',
        'full_name': 'Sir John Reyes',
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  });

  tearDown(() async {
    final db = await DatabaseHelper().database;
    await db.delete('conversations');
    await db.delete('messages');
  });

  group('Contacts Database & State Integration', () {
    test('DatabaseHelper loads users with role, grade, and section', () async {
      final dbHelper = DatabaseHelper();
      final users = await dbHelper.getUsers();

      expect(users.isNotEmpty, isTrue);

      // Verify teachers
      final teachers = users.where((u) => u['role'] == 'admin' || u['role'] == 'super_admin');
      expect(teachers.isNotEmpty, isTrue);

      // Verify students with section and grade
      final students = users.where((u) => u['role'] == 'student');
      expect(students.isNotEmpty, isTrue);

      final maria = students.firstWhere((s) => s['id'] == 'student_1');
      expect(maria['full_name'], 'Maria Lopez');
      expect(maria['section'], contains('Emerald'));
      expect(maria['grade'], 'Grade 10');
    });

    test('ChatNotifier.loadAvailableUsers populates availableUsers with student & teacher metadata', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(chatProvider.notifier).loadAvailableUsers();
      final chatState = container.read(chatProvider);

      expect(chatState.availableUsers.isNotEmpty, isTrue);

      final maria = chatState.availableUsers.firstWhere((u) => u.id == 'student_1');
      expect(maria.role, 'student');
      expect(maria.section, contains('Emerald'));
      expect(maria.grade, 'Grade 10');

      final teacher = chatState.availableUsers.firstWhere((u) => u.id == 'teacher_1');
      expect(teacher.role, 'teacher');
    });

    test('getOrCreateConversation creates a 1-on-1 direct conversation with target user', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(authProvider.notifier).state = User(
        id: 'teacher_1',
        email: 'john.reyes@deped.gov.ph',
        role: 'teacher',
        fullName: 'Sir John Reyes',
      );

      await container.read(chatProvider.notifier).loadAvailableUsers();

      final convo = await container.read(chatProvider.notifier).getOrCreateConversation('student_1');
      expect(convo, isNotNull);
      expect(convo!.type, 'direct');
      expect(convo.name, 'Maria Lopez');

      // Second call should return the exact same conversation
      final convo2 = await container.read(chatProvider.notifier).getOrCreateConversation('student_1');
      expect(convo2!.id, convo.id);

      // Check SQLite persistence
      final db = await DatabaseHelper().database;
      final saved = await db.query('conversations', where: 'id = ?', whereArgs: [convo.id]);
      expect(saved.length, 1);
      expect(saved.first['type'], 'direct');
    });
  });

  group('ChatListScreen Contacts Directory UI', () {
    testWidgets('Renders Chats and Contacts tabs and switches between them', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(authProvider.notifier).state = User(
        id: 'admin_1',
        email: 'aira@admin',
        role: 'admin',
        fullName: 'Aira Admin',
      );

      await tester.runAsync(() async {
        await container.read(chatProvider.notifier).loadAvailableUsers();
        await container.read(chatProvider.notifier).loadLocalConversations();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ChatListScreen(),
          ),
        ),
      );

      // Advance frames and async isolate
      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      expect(find.text('Messages & Contacts'), findsOneWidget);
      expect(find.byKey(const Key('tab_chats')), findsOneWidget);
      expect(find.byKey(const Key('tab_contacts')), findsOneWidget);

      // Tap Contacts tab
      await tester.tap(find.byKey(const Key('tab_contacts')));
      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      // Verify contact filters and elements
      expect(find.text('All Contacts'), findsOneWidget);
      expect(find.text('Teachers'), findsOneWidget);
      expect(find.text('Students'), findsOneWidget);

      // Search for Maria Lopez
      await tester.enterText(find.byType(TextField).last, 'Maria Lopez');
      await tester.pumpAndSettle();

      // Verify student labeling and clean contact card
      expect(find.widgetWithText(ListTile, 'Maria Lopez'), findsOneWidget);
      expect(find.text('Student'), findsWidgets);
      expect(find.text('maria@test.com'), findsOneWidget);

      // Search for Sir John Reyes
      await tester.enterText(find.byType(TextField).last, 'Sir John Reyes');
      await tester.pumpAndSettle();

      // Verify teacher labeling
      expect(find.widgetWithText(ListTile, 'Sir John Reyes'), findsOneWidget);
      expect(find.text('Teacher'), findsWidgets);

      // Search for Maria Lopez again to tap on contact and view profile modal
      await tester.enterText(find.byType(TextField).last, 'Maria Lopez');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ListTile, 'Maria Lopez'));
      await tester.pumpAndSettle();

      // Verify profile modal contents
      expect(find.text('Grade Level'), findsOneWidget);
      expect(find.text('Grade 10'), findsOneWidget);
      expect(find.text('Section'), findsOneWidget);
      expect(find.textContaining('Emerald'), findsWidgets);
      expect(find.text('Account Role'), findsOneWidget);
      expect(find.text('Learner'), findsOneWidget);
      expect(find.text('Message Maria'), findsOneWidget);

      // Dismiss profile sheet
      Navigator.of(tester.element(find.text('Grade Level'))).pop();
      await tester.pumpAndSettle();
    });

    testWidgets('Filter by Teachers hides students', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(authProvider.notifier).state = User(
        id: 'admin_1',
        email: 'aira@admin',
        role: 'admin',
        fullName: 'Aira Admin',
      );

      await tester.runAsync(() async {
        await container.read(chatProvider.notifier).loadAvailableUsers();
        await container.read(chatProvider.notifier).loadLocalConversations();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ChatListScreen(),
          ),
        ),
      );

      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      // Switch to Contacts tab
      await tester.tap(find.byKey(const Key('tab_contacts')));
      await tester.pumpAndSettle();

      // Tap Teachers filter pill
      await tester.tap(find.text('Teachers'));
      await tester.pumpAndSettle();

      // Search for Sir John Reyes
      await tester.enterText(find.byType(TextField).last, 'Sir John');
      await tester.pumpAndSettle();

      expect(find.text('Sir John Reyes'), findsOneWidget);
      expect(find.text('Maria Lopez'), findsNothing);
    });

    testWidgets('Long press on conversation opens options sheet with Edit, Archive, and Delete', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(authProvider.notifier).state = User(
        id: 'teacher_1',
        email: 'john.reyes@deped.gov.ph',
        role: 'teacher',
        fullName: 'Sir John Reyes',
      );

      // Initialize users and create a test conversation
      await tester.runAsync(() async {
        await container.read(chatProvider.notifier).loadAvailableUsers();
        final convo = await container.read(chatProvider.notifier).getOrCreateConversation('student_1');
        expect(convo, isNotNull);
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ChatListScreen(),
          ),
        ),
      );

      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      // Maria Lopez conversation should appear in active chats
      expect(find.text('Maria Lopez'), findsOneWidget);

      // Long press the conversation
      await tester.longPress(find.text('Maria Lopez'));
      await tester.pumpAndSettle();

      // Verify options sheet
      expect(find.text('Edit Name'), findsOneWidget);
      expect(find.text('Archive Chat'), findsOneWidget);
      expect(find.text('Delete Chat'), findsOneWidget);

      // Tap Archive Chat
      await tester.tap(find.text('Archive Chat'));
      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pump(const Duration(milliseconds: 500));

      // Verify it moved to archived
      expect(find.text('No active conversations yet'), findsOneWidget);
      expect(find.text('Archived (1)'), findsOneWidget);

      // Tap Archived pill
      await tester.tap(find.text('Archived (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Now Maria Lopez conversation should appear in archived view
      expect(find.text('Maria Lopez'), findsOneWidget);

      // Long press in archived view and Unarchive
      await tester.longPress(find.text('Maria Lopez'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Unarchive Chat'), findsOneWidget);
      await tester.tap(find.text('Unarchive Chat'));
      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pump(const Duration(milliseconds: 500));

      // Tap All pill
      await tester.tap(find.text('All'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Maria Lopez'), findsOneWidget);
    });

    testWidgets('Swipe right triggers Edit Name dialog and swipe left triggers options', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(authProvider.notifier).state = User(
        id: 'teacher_1',
        email: 'john.reyes@deped.gov.ph',
        role: 'teacher',
        fullName: 'Sir John Reyes',
      );

      await tester.runAsync(() async {
        await container.read(chatProvider.notifier).loadAvailableUsers();
        await container.read(chatProvider.notifier).getOrCreateConversation('student_1');
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ChatListScreen(),
          ),
        ),
      );

      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      // Swipe right on conversation
      await tester.drag(find.text('Maria Lopez'), const Offset(500, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify Edit Name dialog appears
      expect(find.text('Edit Chat Name'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Swipe left on conversation
      await tester.drag(find.text('Maria Lopez'), const Offset(-500, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify options sheet appears
      expect(find.text('Archive Chat'), findsOneWidget);
      expect(find.text('Delete Chat'), findsOneWidget);
      Navigator.of(tester.element(find.text('Archive Chat'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  group('Subject Creation Clean Workflow', () {
    testWidgets('Creating subject does not show group chat dialogs or toggle', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(body: SubjectsMgmtScreen()),
          ),
        ),
      );

      for (int i = 0; i < 5; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      // Tap Create New Subject
      await tester.tap(find.text('Create New Subject'));
      for (int i = 0; i < 6; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 80)));
        await tester.pump(const Duration(milliseconds: 80));
      }

      // Verify no group chat toggle in the sheet
      expect(find.text('Auto-create Subject Group Chat'), findsNothing);
      expect(find.text('+ Group Chat'), findsNothing);
      expect(find.byType(Switch), findsNothing);
      await tester.pump(const Duration(seconds: 11));
    });
  });

  group('NewConversationModal Reachability & Modern Design', () {
    testWidgets('Modal opens with safe top offset and reachable close button that dismisses sheet', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(authProvider.notifier).state = User(
        id: 'admin_1',
        email: 'aira@admin',
        role: 'admin',
        fullName: 'Aira Admin',
      );

      await tester.runAsync(() async {
        await container.read(chatProvider.notifier).loadAvailableUsers();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showNewConversationModal(context),
                  child: const Text('Open Modal'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Modal
      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Verify modal header is visible and properly formatted
      expect(find.text('New Conversation'), findsOneWidget);

      // Verify close button exists with Key and is positioned safely below top edge
      final closeBtnFinder = find.byKey(const Key('modal_close_button'));
      expect(closeBtnFinder, findsOneWidget);

      final closeBtnOffset = tester.getTopLeft(closeBtnFinder);
      expect(closeBtnOffset.dy, greaterThan(60.0));

      // Verify Segmented Tabs exist (Direct Message & New Group for Admin)
      expect(find.text('Direct Message'), findsOneWidget);
      expect(find.text('New Group'), findsOneWidget);

      // Verify Maria Lopez is rendered
      expect(find.text('Maria Lopez'), findsOneWidget);

      // Tap close button to dismiss modal
      await tester.tap(closeBtnFinder);
      await tester.pumpAndSettle();

      // Verify modal is dismissed
      expect(find.text('New Conversation'), findsNothing);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(seconds: 11));
    });
  });
}
