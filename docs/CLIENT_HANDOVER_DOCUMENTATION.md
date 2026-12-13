# AIRA / AIRAMP — Client System Handover Documentation

**Prepared for:** Christian Evangelista (`evangelistachristian88@gmail.com`)  
**System:** AIRA / AIRAMP (Adaptive & Inclusive Resource-Accessible Learning Management Platform)  
**Handover Date:** December 13, 2026  

---

## 1. Executive Summary

AIRA / AIRAMP is a cross-platform (Web & Android) hybrid learning management and multi-campus governance platform designed for **online cloud synchronization** and **offline-first resilience** via Local SQLite caching.

All core external cloud services have been migrated to and configured under the client's account (`evangelistachristian88@gmail.com`).

---

## 2. Cloud Services & Infrastructure Overview

| Service | Account / Project Identifier | Primary Purpose in AIRAMP | Code Configuration |
| :--- | :--- | :--- | :--- |
| **Supabase** | Project `AIRA` (`fgxmlymdrmyygaxnmdjn`)<br>URL: `https://fgxmlymdrmyygaxnmdjn.supabase.co`<br>Region: Singapore (`ap-southeast-1`) | **Relational Database & Real-Time WebSockets:** Stores structured academic/messaging tables and streams live updates (`announcements`, `assignments`, `messages`, `quizzes`, etc.) without hitting Firestore read/write quotas. | [`supabase_service.dart`](../airamp_flutter/lib/src/core/database/supabase_service.dart) |
| **Cloudflare R2** | Account ID: `feabb30d0c186b5fb50f35b02999e536`<br>Bucket: `aira-storage`<br>Public URL: `https://pub-9ae6b7cfe82042999b5c0f74365fa69b.r2.dev` | **Binary Object Storage ($0 Egress):** Stores uploaded handout PDFs, assignment attachments, student file/image submissions, curriculum media, and chat file attachments using AWS SigV4 signed `PUT` requests (10 GB/month free tier). | [`cloudflare_r2_service.dart`](../airamp_flutter/lib/src/core/services/cloudflare_r2_service.dart)<br>[`cloud_storage_service.dart`](../airamp_flutter/lib/src/core/services/cloud_storage_service.dart) |
| **Brevo** | Verified Sender: `evangelistachristian88@gmail.com` | **Transactional Email Transport:** Sends OTP verification codes, password reset codes, new-account credential emails, and inquiry replies over HTTPS REST API (`Port 443`), avoiding cloud SMTP port restrictions. | Used by [`smtp_bridge.py`](../render_deploy/smtp_bridge.py) via Render env var `BREVO_API_KEY` |
| **Render** | Service: `aira-smtp-bridge-client`<br>URL: `https://aira-smtp-bridge-client.onrender.com`<br>Region: Singapore (`Free` plan) | **Cloud Email Relay & Queue Worker:** Runs `render_deploy/smtp_bridge.py` to accept `/send-email` HTTP requests from Web/Mobile clients, poll the Firestore `mail` queue, and dispatch emails via Brevo (with Gmail SMTP fallback). | [`render.yaml`](../render_deploy/render.yaml)<br>[`smtp_bridge.py`](../render_deploy/smtp_bridge.py)<br>[`email_config.dart`](../airamp_flutter/lib/src/core/config/email_config.dart) |
| **UptimeRobot** | Monitor: `https://aira-smtp-bridge-client.onrender.com/`<br>Interval: Every 5 minutes | **Keep-Alive & Downtime Alerting:** Pings the Render email relay every 5 minutes (`200 OK` on `HEAD`/`GET`) so the Render Free instance stays awake and sends email alerts to `evangelistachristian88@gmail.com` if downtime occurs. | Configured in UptimeRobot Dashboard |
| **Google Firebase** | Active App Config: `aira-demo-live`<br>(`.firebaserc` aliases: `default` = `aira-demo-live`, `prod` = `aira-app-database`) | **Web Hosting, Anonymous Auth & Legacy/Fallback Sync:** Hosts the compiled Flutter Web app, provides `FirebaseAuth` anonymous sessions for security rules, supports cross-device Firestore lookup/sync + `mail` fallback queue, and serves as secondary file storage fallback. | [`firebase_options.dart`](../airamp_flutter/lib/firebase_options.dart)<br>[`.firebaserc`](../.firebaserc)<br>[`firestore_service.dart`](../airamp_flutter/lib/src/core/database/firestore_service.dart) |
| **Local SQLite (`DatabaseHelper`)** | Web: In-Memory SQLite + `SharedPreferences` cache<br>Android: `airamp_local.db` | **Offline-First Persistence & Speed:** Powers instant local queries, offline quiz/lesson access, and local caching synchronized with cloud records. | [`database_helper.dart`](../airamp_flutter/lib/src/core/database/database_helper.dart) |

> **Firebase Alignment Note:** The Flutter app currently initializes against Firebase project `aira-demo-live` (`firebase_options.dart`), while the Render service `FIREBASE_PROJECT_ID` environment variable is set to `aira-app-database`. Direct HTTP email requests (`/send-email`) to Render work immediately regardless, while if the Firestore `mail` fallback queue is ever used, ensure Firebase ownership and `FIREBASE_PROJECT_ID` point to the same active Firebase project.

---

## 3. System Architecture & End-to-End Processes

```text
+-------------------------------------------------------------------+
|                     AIRAMP Web & Android Clients                  |
|            (Flutter + Riverpod + GoRouter + Local SQLite)         |
+-------------------------------------------------------------------+
     |                    |                       |               |
     | Binary Files       | Tables & Realtime     | Auth/Sync     | Emails / OTPs
     v                    v                       v               v
+--------------+   +---------------+   +------------------+   +------------------------+
| Cloudflare R2|   |   Supabase    |   | Google Firebase  |   | Render Email Bridge    |
| aira-storage |   | PostgreSQL +  |   | Auth / Hosting / |   | aira-smtp-bridge-client|
| ($0 Egress)  |   | WebSockets    |   | Firestore Sync   |   |  -> Brevo HTTPS API    |
+--------------+   +---------------+   +------------------+   +------------------------+
                                                                        ^
                                                                        | 5-min ping
                                                              +-------------------+
                                                              |    UptimeRobot    |
                                                              +-------------------+
```

### 3.1 App Startup & Session Lifecycle
1. **Service Initialization (`main.dart`):** Initializes Supabase (`SupabaseService.supabaseUrl` & `supabasePublishableKey`) and Firebase (`DefaultFirebaseOptions.currentPlatform`), ensuring an anonymous `FirebaseAuth` session for Firestore rules.
2. **Session Restore:** `AuthNotifier.bootstrap()` restores the persisted user session from SQLite (Android) or `WebSessionHelper` session storage (Web) and launches `NotificationSyncService` and `AiraVoiceService`.
3. **Update Check:** `AppUpdateService` checks Firebase Hosting (`/downloads/version.json`) non-blockingly for newer app releases.

### 3.2 Authentication & Mandatory Password Change Process
1. **Strict Institutional ID Login (`AuthRepository.login`):** Users log in using their **Institutional ID** (emails containing `@` are rejected with `"Wrong User ID. ID only."`).
2. **Two-Tier Credential Verification:**
   * First checks **Local SQLite** using salted SHA-256 (`DatabaseHelper.verifyPassword`).
   * If not found or mismatched locally (e.g., new account created on another device or reset password), performs a fast lookup via **`FirestoreService.findUserById`** and caches verified credentials locally.
3. **Campus Assignment Check:** Campus Admins (`admin`) whose `school_id` is empty or `unassigned` are blocked from logging in until assigned to a campus by the Super Administrator.
4. **First-Login Lock:** Accounts flagged with `must_change_password = 1` are locked onto their **Profile** screen (`RequiredChangePasswordDialog` / router guard) until they set a new personal password.

### 3.3 Hybrid Data & File Processing
1. **Structured & Real-Time Data:**
   * Tables such as `users`, `schools`, `sections`, `subjects`, `announcements`, `assignments`, `submissions`, `quizzes`, `quiz_attempts`, `conversations`, `conversation_participants`, and `messages` are stored locally in SQLite and synchronized with Supabase and Firestore.
   * **Real-Time Streams:** `SupabaseService` maintains WebSocket streams for `announcements`, `messages`, `quizzes`, `assignments`, and `notifications`.
   * **Deletion Tombstones:** Deleted quizzes and assignments are awaited across cloud backends and recorded in `SharedPreferences` (`permanently_deleted_quizzes`, `permanently_deleted_assignments`) so offline sync never resurrects deleted items.
2. **File Uploads (Handouts, Submissions, Chat Attachments):**
   * `CloudStorageService` uploads binary files directly to **Cloudflare R2** (`aira-storage`) via AWS SigV4 signed `PUT` requests (falling back to Firebase Storage if R2 is unreachable).
   * The resulting public URL (`https://pub-9ae6b7cfe82042999b5c0f74365fa69b.r2.dev/...`) is saved in the database record rather than storing large blobs in the database.

### 3.4 Email, OTP & Credential Delivery Process
Implemented in `EmailService._deliverEmail` and `render_deploy/smtp_bridge.py`:
1. **Native Direct SMTP (Mobile/Desktop only):** Attempts direct Gmail SMTP if running outside Web.
2. **Render Cloud Bridge (Primary for Web & Fallback for Mobile):** Sends an HTTPS `POST` to `https://aira-smtp-bridge-client.onrender.com/send-email`. `smtp_bridge.py` enforces rate limits and dispatches via **Brevo HTTPS API (`Port 443`)** (with Gmail SMTP fallback for local execution).
3. **Cloud Firestore Queue Fallback:** If direct bridge HTTP fails, `EmailService` writes a `status: "pending"` document to the Firestore `mail` collection. The Render service polls Firestore every `5` seconds (`POLL_INTERVAL`), sends the email via Brevo, and updates the status to `sent_via_smtp` or `failed`.

### 3.5 Curriculum & Assistive Learning Workflow
1. **Curriculum Hierarchy:** **Subject -> Topic -> Learning Outcome (LO) -> Contents / Questions / Module Flashcards**.
2. **PDF Module Parsing (`PdfModuleParserService`):** Teachers can upload DepEd/CHED or school PDF modules to automatically extract lessons, learning outcomes, lecture notes, quiz questions, and interactive Gizmo flashcards.
3. **Assistive & Accessibility Features:** The floating **AIRA Assistant** (`AiraFloatingAssistant`) supports drag-and-snap positioning, hold-to-scan screen text extraction, and voice speech playback (`AiraVoiceService`) for inclusive learning.

---

## 4. User Roles, IDs & Permissions (RBAC)

User roles are enforced both in account records and automatically validated by **Institutional ID prefix** (`InstitutionalIdHelper` and `User.hasPermission` in `auth_provider.dart`):

| Role | ID Prefix Format | Primary Portal & Screens | Key Permissions & Capabilities |
| :--- | :--- | :--- | :--- |
| **Super Administrator** (`super_admin`) | `SA-000-XXXX`<br>*(Root account: `SA-000-0001` / `evangelistachristian88@gmail.com`)* | **Governance Portal** (`/super-admin`)<br>Tabs: Overview, Campuses, Admins, Security Logs, Chat, Profile | • Full global permissions (`hasPermission` returns `true` for all scopes).<br>• Register/manage **Campuses / Schools** (auto-generates unique campus codes such as `QCS-01`) and assign Campus Admins.<br>• Create, edit, archive, and manage **Campus Admins** and additional **Super Admins**.<br>• Inspect cross-campus analytics & enrollment trajectories.<br>• Review cryptographic **System Audit Logs** (`CRITICAL`, `ELEVATED`, `NOTICE`, `INFO`).<br>• *Protection:* The root account (`SA-000-0001` / `evangelistachristian88@gmail.com`) cannot be deactivated or deleted. |
| **Campus Administrator** (`admin`) | `A-100-XXXX`<br>*(Legacy: `ADM-XX`)* | **Admin Portal** (`/admin/dashboard`)<br>Views: Analytics, Students, Teachers, Subjects, Enrollment Keys, Announcements & Inquiries, Chat, Scores, Sections, Schedules, Profile | • Scoped strictly to their assigned `school_id` (must be assigned to a campus to log in).<br>• Manage **Students** and **Teachers** (individual creation or CSV bulk import).<br>• Create & manage **Sections**, **Subjects**, and **Class Schedules**.<br>• Generate/manage **Enrollment Keys & Invitation Codes** (`reg_links` / QR codes).<br>• Publish school-wide **Announcements** and reply to **Inquiries**.<br>• View **Quiz Scores** & **Analytics**.<br>• Execute end-of-term **Semester Archiving** (verified PDF/Excel ZIP exports) and **Selective Purge**. |
| **Teacher / Faculty** (`teacher`) | `T-100-XXXX`<br>*(Legacy: `002-XXXX`)* | **Teacher Portal** (`/teacher/dashboard`)<br>Tabs: Dashboard, Subjects, Schedule, Students, Chat, Profile | • Create and organize **Topics**, **Learning Outcomes**, and **Contents**; upload PDF modules for automated parsing and handout attachments (stored on R2).<br>• Create/publish **Quizzes** (with time limits, passing scores, and schedules) and **Assignments**.<br>• View **Quiz Item Analysis**, **Assignment/Quiz Rosters**, and **grade submissions**.<br>• Post section **Announcements**, manage **Class Schedules**, and chat with students/admins. |
| **Student** (`student`) | `S-100-XXXX`<br>*(Legacy: `001-XXXX`)* | **Student Portal** (`/student/home`)<br>Tabs: Dashboard, Subjects, Calendar, Quizzes, Chat, plus Submissions & Profile | • Access enrolled **Subjects**, topics, handouts, and **Gizmo Flashcards**.<br>• Take scheduled **Quizzes** and review **Quiz History** & mastery progress.<br>• Submit **Assignments** (text, documents, or compressed images uploaded to Cloudflare R2).<br>• View **Class Calendar**, announcements, and real-time **Chat**.<br>• Use the **AIRA Voice/Screen Reader Assistant**. |

---

## 5. Creation & Handling of Information

### 5.1 How Accounts & Data Are Created
1. **Super Admin & Campus Admin Provisioning:**
   * Super Admins create Campus Admins (`SuperAdminAdminsTab`); Campus Admins create Teachers and Students individually or in batches via **CSV Bulk Import** (`BulkImportModal` / `TeacherBulkImportModal`).
   * The system automatically assigns the next sequential Institutional ID (`SA-000-XXXX`, `A-100-XXXX`, `T-100-XXXX`, `S-100-XXXX`), generates a temporary password, hashes it with a unique 16-byte cryptographic random salt (`sha256("$password::$salt")`), sets `must_change_password = 1`, saves to SQLite/Cloud, and emails the login credentials via `EmailService.sendAccountCredentials`.
2. **Student Self-Registration (`/signup`):**
   * Students provide their name, username, email, password, and an optional **Section Enrollment Key** (typed or scanned via QR code and validated against `verifySectionKey`).
   * Requires **6-digit Email OTP verification** (`OtpService.requestEmailVerificationOtp`) before account creation is finalized.
3. **Teacher Invitation Registration (`/admin-signup`):**
   * Requires a valid **invitation code** generated in `reg_links` by a Campus Admin, an official **`@deped.gov.ph` email address**, and a password of at least 8 characters.

### 5.2 How Sensitive Information & Security Are Handled
* **Password Hashing:** All newly created/updated passwords use per-user 16-byte random salts with SHA-256 (`DatabaseHelper.hashPassword`). Legacy unsalted entries are automatically upgraded to salted SHA-256 on successful login.
* **OTP Rate Limiting & Lockouts (`OtpService`):** OTP requests enforce a **60-second cooldown** and a **5 requests per 15-minute** sliding window, with temporary account lockouts after repeated failed verification attempts.
* **Audit Logging (`system_audit_logs`):** Administrative actions (account creation, password changes, role updates, archives, exports, security events) are logged with actor ID, campus ID, timestamp, and verified with SHA-256 integrity hashes in the Super Admin Security tab.
* **Privacy & Email Masking:** Forgot-password flows mask registered email addresses (e.g., `e***8@gmail.com`) via `OtpService.maskEmail`.

### 5.3 Core Database Tables
The system manages the following relational tables (across SQLite and Supabase/Firestore):
* **Identity & Governance:** `users`, `sessions`, `schools`, `reg_links`, `system_audit_logs`, `app_settings`
* **Academics & Content:** `sections`, `subjects`, `topics`, `learning_outcomes`, `contents`, `module_flashcards`, `class_schedules`, `enrollments`, `student_progress`
* **Assessments & Submissions:** `quizzes`, `questions`, `quiz_assignments`, `quiz_attempts`, `assignments`, `submissions`
* **Communication & Governance:** `announcements`, `inquiries`, `notifications`, `conversations`, `conversation_participants`, `messages`

### 5.4 Archiving, Retention & Semester Reset
1. **Account Archiving:** Admins, teachers, and students can be archived (`is_archived = 1`, `archived_at`) instead of being permanently erased, preserving historical submissions and audit trails.
2. **Semester Record Archiving (`SemesterRecordArchivingService`):** At the end of a term, Campus Admins generate **PDF** and **Excel ZIP** archive packages containing all student grades, quiz attempts, and assignment submissions, complete with an `archive_checksum` recorded on the school record.
3. **Selective Semester Purge (`SemesterSelectivePurgeService`):** After verifying the exported archive, Admins can selectively clear term-bound operational records for the new semester while preserving institutional structure and user accounts.

---

## 6. Operational Maintenance & Deployment Guide

### 6.1 Rebuilding & Deploying the App
Whenever source code or configuration values change, run the release script from the repository root (`c:\Users\Neil\Documents\AIRA\AIRAMP`):
```bat
deploy_hosting.bat
```
This script:
1. Compiles the Flutter Web release (`flutter build web --release`)
2. Builds the Android release APK (`flutter build apk --release`)
3. Deploys Web Hosting and Firestore rules via `npx firebase deploy --only hosting,firestore:rules`

*(After deploying Web Hosting, perform a hard refresh `Ctrl + Shift + R` in the browser to clear cached service workers.)*

### 6.2 Client Credential & Account Checklist
| Service | Login Email | Routine Things to Monitor |
| :--- | :--- | :--- |
| **Supabase** | `evangelistachristian88@gmail.com` | Database size/usage; keep Realtime enabled on `announcements`, `assignments`, `messages`, `quizzes` (and `conversations`/`notifications`). |
| **Cloudflare R2** | `evangelistachristian88@gmail.com` | Bucket `aira-storage` usage (10 GB free/month); do not delete the R2 API token or CORS policy. |
| **Brevo** | `evangelistachristian88@gmail.com` | Daily free email sending quota and verified sender status; keep IP restriction disabled unless using static outbound IPs. |
| **Render** | `evangelistachristian88@gmail.com` | Keep `aira-smtp-bridge-client` as the sole Free Web Service in its workspace (1 service × 24h × 31d = 744 hrs, within the 750 free hours/month limit). |
| **UptimeRobot** | `evangelistachristian88@gmail.com` | Confirm the 5-minute monitor for `https://aira-smtp-bridge-client.onrender.com/` stays **Up**. |

### 6.3 Post-Handover Security Best Practices
1. Log in as Root Super Admin (`SA-000-0001`) and verify/update your personal password in **Profile** settings.
2. In [`email_config.dart`](../airamp_flutter/lib/src/core/config/email_config.dart) and [`smtp_bridge.py`](../render_deploy/smtp_bridge.py), keep sensitive passwords/API keys in **Render Environment Variables** or `--dart-define` build flags rather than committing real credentials to public repositories.
3. Delete any temporary migration dumps (such as `aira_supabase_backup.sql`) and retire/delete the developer's old cloud projects once the live deployment is confirmed working.
