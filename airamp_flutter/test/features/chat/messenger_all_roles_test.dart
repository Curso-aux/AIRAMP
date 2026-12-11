import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:airamp_flutter/src/core/database/database_helper.dart';
import 'package:airamp_flutter/src/features/auth/application/auth_provider.dart';
import 'package:airamp_flutter/src/features/chat/application/chat_provider.dart';
import 'package:airamp_flutter/src/features/chat/domain/chat_models.dart';
import 'package:airamp_flutter/src/features/chat/presentation/chat_room_screen.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = await DatabaseHelper().database;

    final seedUsers = [
      {
        'id': 'super_admin_main',
        'email': 'super@aira.edu',
        'username': 'superadmin',
        'password': 'Password@123',
        'role': 'super_admin',
        'full_name': 'Global Super Admin',
        'school_id': 'sch_main',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'admin_campus_a',
        'email': 'admin.a@aira.edu',
        'username': 'admin_a',
        'password': 'Password@123',
        'role': 'admin',
        'full_name': 'Campus A Admin',
        'school_id': 'sch_campus_a',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'admin_campus_b',
        'email': 'admin.b@aira.edu',
        'username': 'admin_b',
        'password': 'Password@123',
        'role': 'admin',
        'full_name': 'Campus B Admin',
        'school_id': 'sch_campus_b',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'teacher_campus_a',
        'email': 'teacher.a@aira.edu',
        'username': 'teacher_a',
        'password': 'Password@123',
        'role': 'teacher',
        'full_name': 'Prof. Elena Santos',
        'school_id': 'sch_campus_a',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'msgr_student_1',
        'email': 'msgr.student1@aira.edu',
        'username': 'msgr_student1',
        'password': 'Password@123',
        'role': 'student',
        'full_name': 'Maria One',
        'grade': 'Grade 10',
        'section': 'Grade 10 - Emerald',
        'school_id': 'sch_campus_a',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'msgr_student_10',
        'email': 'msgr.student10@aira.edu',
        'username': 'msgr_student10',
        'password': 'Password@123',
        'role': 'student',
        'full_name': 'Carlos Ten',
        'grade': 'Grade 10',
        'section': 'Grade 10 - Emerald',
        'school_id': 'sch_campus_a',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'student_campus_b',
        'email': 'student.b@aira.edu',
        'username': 'student_b',
        'password': 'Password@123',
        'role': 'student',
        'full_name': 'Other Campus Student',
        'grade': 'Grade 10',
        'section': 'Grade 10 - Ruby',
        'school_id': 'sch_campus_b',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
    ];

    for (final u in seedUsers) {
      await db.insert('users', u, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  });

  tearDownAll(() async {
    final db = await DatabaseHelper().database;
    for (final id in const [
      'super_admin_main',
      'admin_campus_a',
      'admin_campus_b',
      'teacher_campus_a',
      'msgr_student_1',
      'msgr_student_10',
      'student_campus_b',
    ]) {
      await db.delete('users', where: 'id = ?', whereArgs: [id]);
    }
  });

  tearDown(() async {
    final db = await DatabaseHelper().database;
    await db.delete('messages');
    await db.delete('conversations');
  });

  group('All-Role Multi-Tenant Messaging & Messenger v2 Flows', () {
    test('Campus Admin sees own campus + Super Admin, isolated from other campuses', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(authProvider.notifier).state = User(
        id: 'admin_campus_a',
        email: 'admin.a@aira.edu',
        role: 'admin',
        fullName: 'Campus A Admin',
        schoolId: 'sch_campus_a',
      );

      await container.read(chatProvider.notifier).loadAvailableUsers();
      final ids = container.read(chatProvider).availableUsers.map((u) => u.id).toSet();

      expect(ids.contains('super_admin_main'), isTrue);
      expect(ids.contains('teacher_campus_a'), isTrue);
      expect(ids.contains('msgr_student_1'), isTrue);
      expect(ids.contains('student_campus_b'), isFalse);
      expect(ids.contains('admin_campus_b'), isFalse);
    });

    test('Super Admin sees all campuses globally and can DM any Campus Admin', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(authProvider.notifier).state = User(
        id: 'super_admin_main',
        email: 'super@aira.edu',
        role: 'super_admin',
        fullName: 'Global Super Admin',
        schoolId: 'sch_main',
      );

      await container.read(chatProvider.notifier).loadAvailableUsers();
      final ids = container.read(chatProvider).availableUsers.map((u) => u.id).toSet();

      expect(ids.contains('admin_campus_a'), isTrue);
      expect(ids.contains('admin_campus_b'), isTrue);
      expect(ids.contains('student_campus_b'), isTrue);

      final convo = await container
          .read(chatProvider.notifier)
          .getOrCreateConversation('admin_campus_a');
      expect(convo, isNotNull);
      expect(convo!.name, 'Campus A Admin');
    });

    test('Overlapping underscore IDs (student_1 vs student_10) never collide', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(authProvider.notifier).state = User(
        id: 'teacher_campus_a',
        email: 'teacher.a@aira.edu',
        role: 'teacher',
        fullName: 'Prof. Elena Santos',
        schoolId: 'sch_campus_a',
      );

      await container.read(chatProvider.notifier).loadAvailableUsers();

      final c1 = await container
          .read(chatProvider.notifier)
          .getOrCreateConversation('msgr_student_1');
      final c10 = await container
          .read(chatProvider.notifier)
          .getOrCreateConversation('msgr_student_10');

      expect(c1, isNotNull);
      expect(c10, isNotNull);
      expect(c1!.id, isNot(equals(c10!.id)));

      await container.read(chatProvider.notifier).sendMessage(c1.id, 'Hi Maria One');
      await container.read(chatProvider.notifier).sendMessage(c10.id, 'Hi Carlos Ten');

      // Reload & normalize — neither thread should corrupt the other
      await container.read(chatProvider.notifier).loadLocalConversations();
      final convos = container.read(chatProvider).conversations;
      final loaded1 = convos.firstWhere((c) => c.id == c1.id);
      final loaded10 = convos.firstWhere((c) => c.id == c10.id);

      expect(loaded1.name, 'Maria One');
      expect(loaded1.lastMessage?.text, 'Hi Maria One');
      expect(loaded10.name, 'Carlos Ten');
      expect(loaded10.lastMessage?.text, 'Hi Carlos Ten');
    });

    test('Group chat creation, replies, reactions, edit, unsend, pin & read persistence', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(authProvider.notifier).state = User(
        id: 'teacher_campus_a',
        email: 'teacher.a@aira.edu',
        role: 'teacher',
        fullName: 'Prof. Elena Santos',
        schoolId: 'sch_campus_a',
      );

      await container.read(chatProvider.notifier).loadAvailableUsers();
      final group = await container
          .read(chatProvider.notifier)
          .createGroupConversation(
            name: 'Grade 10 Study Group',
            memberIds: ['msgr_student_1', 'msgr_student_10'],
          );

      expect(group, isNotNull);
      expect(group!.isGroup, isTrue);
      expect(group.participantIds, containsAll(['teacher_campus_a', 'msgr_student_1', 'msgr_student_10']));

      // Send a message, reply to it, react, edit, and unsend
      await container.read(chatProvider.notifier).sendMessage(group.id, 'Original note');
      final msgs1 = container.read(chatProvider).messages[group.id]!;
      final originalMsg = msgs1.last;
      expect(originalMsg.text, 'Original note');

      // Reply
      await container.read(chatProvider.notifier).sendMessage(
            group.id,
            'Follow-up reply',
            replyTo: originalMsg,
          );
      final msgs2 = container.read(chatProvider).messages[group.id]!;
      final replyMsg = msgs2.last;
      expect(replyMsg.replyToId, originalMsg.id);
      expect(replyMsg.replyPreviewText, 'Original note');

      // Reaction toggle on/off
      await container.read(chatProvider.notifier).toggleReaction(group.id, originalMsg.id, '👍');
      var reactedMsg = container
          .read(chatProvider)
          .messages[group.id]!
          .firstWhere((m) => m.id == originalMsg.id);
      expect(reactedMsg.reactions['👍'], contains('teacher_campus_a'));

      // Edit
      await container.read(chatProvider.notifier).editMessage(group.id, originalMsg.id, 'Edited note');
      reactedMsg = container
          .read(chatProvider)
          .messages[group.id]!
          .firstWhere((m) => m.id == originalMsg.id);
      expect(reactedMsg.text, 'Edited note');
      expect(reactedMsg.isEdited, isTrue);

      // Unsend
      await container.read(chatProvider.notifier).deleteMessage(group.id, replyMsg.id);
      final unsentMsg = container
          .read(chatProvider)
          .messages[group.id]!
          .firstWhere((m) => m.id == replyMsg.id);
      expect(unsentMsg.isDeleted, isTrue);

      // Pin & Mute
      await container.read(chatProvider.notifier).togglePinConversation(group.id);
      await container.read(chatProvider.notifier).toggleMuteConversation(group.id);
      final updatedGroup =
          container.read(chatProvider).conversations.firstWhere((c) => c.id == group.id);
      expect(updatedGroup.isPinned, isTrue);
      expect(updatedGroup.isMuted, isTrue);

      // Switch to msgr_student_1: verifies full userDirectory resolves classmate/teacher names & read stays 0 after reload!
      container.read(authProvider.notifier).state = User(
        id: 'msgr_student_1',
        email: 'msgr.student1@aira.edu',
        role: 'student',
        fullName: 'Maria One',
        section: 'Grade 10 - Emerald',
        schoolId: 'sch_campus_a',
      );

      await container.read(chatProvider.notifier).loadAvailableUsers();
      await container.read(chatProvider.notifier).loadLocalConversations();

      final studentState = container.read(chatProvider);
      // Student sees same-section classmate in contacts & userDirectory, and NEVER sees Admin/Super Admin
      expect(studentState.availableUsers.any((u) => u.id == 'msgr_student_10'), isTrue);
      expect(studentState.availableUsers.any((u) => u.id == 'admin_campus_a'), isFalse);
      expect(studentState.availableUsers.any((u) => u.id == 'super_admin_main'), isFalse);
      expect(studentState.availableUsers.any((u) => u.id == 'student_campus_b'), isFalse);
      expect(studentState.resolveUser('msgr_student_10')?.fullName, 'Carlos Ten');

      final studentGroup = studentState.conversations.firstWhere((c) => c.id == group.id);
      expect(studentGroup.unreadCount, greaterThan(0));

      await container.read(chatProvider.notifier).markConversationAsRead(group.id);
      await container.read(chatProvider.notifier).loadLocalConversations();
      final afterReload =
          container.read(chatProvider).conversations.firstWhere((c) => c.id == group.id);
      expect(afterReload.unreadCount, 0);
    });

    test('UTC timestamp ordering stays chronological regardless of timezone format', () {
      final mUtc = ChatMessage(
        id: 'm1',
        conversationId: 'c1',
        senderId: 'u1',
        text: 'First (07:00 UTC)',
        createdAt: '2026-12-11T07:00:00.000Z',
      );
      final mOffset = ChatMessage(
        id: 'm2',
        conversationId: 'c1',
        senderId: 'u2',
        text: 'Second (15:05 UTC+8 = 07:05 UTC)',
        createdAt: '2026-12-11T15:05:00.000+08:00',
      );
      expect(mUtc.createdAtUtc.isBefore(mOffset.createdAtUtc), isTrue);
    });

    test('Heals legacy +8h corrupted timestamps and formats in Philippine Standard Time (UTC+8)', () {
      // Mirrors the live Supabase rows:
      // 1) "hi" sent at 8:55:35 PM PHT (12:55:35 UTC)
      // 2) "yo wsp" sent at 8:55:41 PM PHT (12:55:41 UTC), but stored by an
      //    older client as "2026-12-11T20:55:41.781+00:00" (+8h shifted!)
      // 3) "👍" sent at 8:57:26 PM PHT (12:57:26 UTC)
      final msgHi = ChatMessage.fromJson({
        'id': 'msg_1796993735103_e1178d',
        'conversation_id': 'sec_chat_SEC-SAPH12',
        'sender_id': 'S-100-0001',
        'text': 'hi',
        'created_at': '2026-12-11T12:55:35.103475+00:00',
      });
      final msgYoWsp = ChatMessage.fromJson({
        'id': 'msg_1796993741781',
        'conversation_id': 'sec_chat_SEC-SAPH12',
        'sender_id': 'T-100-0001',
        'text': 'yo wsp',
        'created_at': '2026-12-11T20:55:41.781+00:00',
      });
      final msgThumb = ChatMessage.fromJson({
        'id': 'msg_1796993846410_16e2af',
        'conversation_id': 'sec_chat_SEC-SAPH12',
        'sender_id': 'S-100-0001',
        'text': '👍',
        'created_at': '2026-12-11T12:57:26.409966+00:00',
      });

      final sorted = [msgThumb, msgYoWsp, msgHi]..sort(ChatTime.compareMessages);
      expect(sorted.map((m) => m.text).toList(), ['hi', 'yo wsp', '👍']);

      expect(ChatTime.formatClockPht(msgHi.createdAt, messageId: msgHi.id), '8:55 PM');
      expect(ChatTime.formatClockPht(msgYoWsp.createdAt, messageId: msgYoWsp.id), '8:55 PM');
      expect(ChatTime.formatClockPht(msgThumb.createdAt, messageId: msgThumb.id), '8:57 PM');

      // Naive Postgres timestamp without timezone suffix is treated as UTC -> +8h PHT
      expect(ChatTime.formatClockPht('2026-12-11T12:55:00'), '8:55 PM');
    });

    test('Student only sees subject teachers and same-section classmates (no Admin/Super Admin)', () async {
      final db = await DatabaseHelper().database;
      await db.insert('users', {
        'id': 'teacher_other_sub',
        'email': 'other.teacher@aira.edu',
        'username': 'teacher_other',
        'password': 'Password@123',
        'role': 'teacher',
        'full_name': 'Unrelated Teacher',
        'school_id': 'sch_campus_a',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await db.insert('users', {
        'id': 'student_other_sec',
        'email': 'other.sec@aira.edu',
        'username': 'student_other_sec',
        'password': 'Password@123',
        'role': 'student',
        'full_name': 'Other Section Student',
        'grade': 'Grade 10',
        'section': 'Grade 10 - Diamond',
        'school_id': 'sch_campus_a',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      final subId = await db.insert('subjects', {
        'name': 'Physics 10',
        'subject_code': 'PHY10-TEST',
        'description': 'Test Subject',
        'teacher_id': 'teacher_campus_a',
        'teacher_name': 'Prof. Elena Santos',
        'school_id': 'sch_campus_a',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      await db.insert('enrollments', {
        'student_id': 'msgr_student_1',
        'subject_id': subId,
        'enrolled_at': DateTime.now().toUtc().toIso8601String(),
        'status': 'active',
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      try {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        container.read(authProvider.notifier).state = User(
          id: 'msgr_student_1',
          email: 'msgr.student1@aira.edu',
          role: 'student',
          fullName: 'Maria One',
          section: 'Grade 10 - Emerald',
          schoolId: 'sch_campus_a',
        );

        await container.read(chatProvider.notifier).loadAvailableUsers();
        final contactIds =
            container.read(chatProvider).availableUsers.map((u) => u.id).toSet();

        // Allowed: enrolled subject teacher + same-section classmate
        expect(contactIds.contains('teacher_campus_a'), isTrue);
        expect(contactIds.contains('msgr_student_10'), isTrue);

        // Blocked: admins, super admins, unrelated teachers, other-section/campus students
        expect(contactIds.contains('admin_campus_a'), isFalse);
        expect(contactIds.contains('super_admin_main'), isFalse);
        expect(contactIds.contains('teacher_other_sub'), isFalse);
        expect(contactIds.contains('student_other_sec'), isFalse);
        expect(contactIds.contains('student_campus_b'), isFalse);

        // Direct DM enforcement
        expect(
          await container.read(chatProvider.notifier).getOrCreateConversation('admin_campus_a'),
          isNull,
        );
        expect(
          await container.read(chatProvider.notifier).getOrCreateConversation('super_admin_main'),
          isNull,
        );
        expect(
          await container.read(chatProvider.notifier).getOrCreateConversation('student_other_sec'),
          isNull,
        );
        final classmateDm = await container
            .read(chatProvider.notifier)
            .getOrCreateConversation('msgr_student_10');
        expect(classmateDm, isNotNull);
        expect(classmateDm!.name, 'Carlos Ten');
      } finally {
        await db.delete('enrollments', where: 'subject_id = ?', whereArgs: [subId]);
        await db.delete('subjects', where: 'id = ?', whereArgs: [subId]);
        await db.delete('users', where: "id IN ('teacher_other_sub','student_other_sec')");
      }
    });

    test('Live broadcast updates inbox preview and unread count immediately without opening room (duplicate-safe)', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(authProvider.notifier).state = User(
        id: 'teacher_campus_a',
        email: 'teacher.a@aira.edu',
        role: 'teacher',
        fullName: 'Prof. Elena Santos',
        schoolId: 'sch_campus_a',
      );

      await container.read(chatProvider.notifier).loadAvailableUsers();
      final group = await container.read(chatProvider.notifier).createGroupConversation(
            name: 'Grade 10 - Emerald Official Group',
            memberIds: ['msgr_student_1'],
          );
      expect(group, isNotNull);

      final incomingPayload = {
        'id': 'msg_${DateTime.now().toUtc().millisecondsSinceEpoch}_live01',
        'conversation_id': group!.id,
        'sender_id': 'msgr_student_1',
        'sender_name': 'Maria One',
        'sender_role': 'student',
        'text': '👍',
        'message_type': 'text',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };

      // Simulate instant Broadcast arrival while teacher is on Messages inbox page
      await container.read(chatProvider.notifier).debugHandleIncomingMessage(incomingPayload);
      var updated = container.read(chatProvider).conversations.firstWhere((c) => c.id == group.id);
      expect(updated.lastMessage?.text, '👍');
      expect(updated.unreadCount, 1);

      // Simulate duplicate PostgresChanges arrival for same msg.id — unread must stay 1!
      await container.read(chatProvider.notifier).debugHandleIncomingMessage(incomingPayload);
      updated = container.read(chatProvider).conversations.firstWhere((c) => c.id == group.id);
      expect(updated.unreadCount, 1);
    });

    testWidgets('ChatRoomScreen composer is text-only with no image or file attachment icons', (tester) async {
      final container = ProviderContainer();

      container.read(authProvider.notifier).state = User(
        id: 'teacher_campus_a',
        email: 'teacher.a@aira.edu',
        role: 'teacher',
        fullName: 'Prof. Elena Santos',
        schoolId: 'sch_campus_a',
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ChatRoomScreen(conversationId: 'sec_chat_SEC-SAPH12'),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.image_outlined), findsNothing);
      expect(find.byIcon(Icons.attach_file_rounded), findsNothing);
      expect(find.byType(TextField), findsOneWidget);

      // Unmount and dispose container cleanly after real SQLite FFI completes.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 11));
      container.dispose();
    });
  });
}
