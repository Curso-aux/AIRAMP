-- ============================================================================
-- AIRAMP Messaging v2 — Meta Messenger-Inspired Schema & Realtime Migration
-- Target Supabase Project: https://fgxmlymdrmyygaxnmdjn.supabase.co
-- Safe to run multiple times (100% idempotent).
-- Paste into Supabase Dashboard -> SQL Editor -> Run.
-- ============================================================================

-- 1. USERS TABLE ALIGNMENT (for cross-device directory & campus scoping)
ALTER TABLE IF EXISTS public.users
  ADD COLUMN IF NOT EXISTS section text,
  ADD COLUMN IF NOT EXISTS grade text,
  ADD COLUMN IF NOT EXISTS school_id text DEFAULT 'sch_main',
  ADD COLUMN IF NOT EXISTS last_seen_at timestamptz;

CREATE INDEX IF NOT EXISTS idx_users_school_role
  ON public.users (school_id, role);

-- 2. CONVERSATIONS TABLE UPGRADE
CREATE TABLE IF NOT EXISTS public.conversations (
  id text PRIMARY KEY,
  is_group boolean NOT NULL DEFAULT false,
  title text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.conversations
  ADD COLUMN IF NOT EXISTS type text NOT NULL DEFAULT 'direct',
  ADD COLUMN IF NOT EXISTS section_key text,
  ADD COLUMN IF NOT EXISTS section_id integer,
  ADD COLUMN IF NOT EXISTS subject_id integer,
  ADD COLUMN IF NOT EXISTS school_id text NOT NULL DEFAULT 'sch_main',
  ADD COLUMN IF NOT EXISTS room_admin_id text,
  ADD COLUMN IF NOT EXISTS room_admin_name text,
  ADD COLUMN IF NOT EXISTS avatar_url text,
  ADD COLUMN IF NOT EXISTS last_message_id text,
  ADD COLUMN IF NOT EXISTS last_message_text text,
  ADD COLUMN IF NOT EXISTS last_message_sender_id text,
  ADD COLUMN IF NOT EXISTS last_message_sender_name text,
  ADD COLUMN IF NOT EXISTS last_message_at timestamptz,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

-- Backfill type & updated_at for legacy conversations
UPDATE public.conversations
SET
  type = CASE WHEN is_group THEN 'group' ELSE 'direct' END,
  updated_at = COALESCE(last_message_at, created_at, now())
WHERE type IS NULL OR updated_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_conversations_school_updated
  ON public.conversations (school_id, updated_at DESC);

CREATE INDEX IF NOT EXISTS idx_conversations_section_key
  ON public.conversations (section_key)
  WHERE section_key IS NOT NULL;

-- 3. CONVERSATION PARTICIPANTS (Per-User Inbox State, Read Receipts, Pin/Mute/Archive)
CREATE TABLE IF NOT EXISTS public.conversation_participants (
  conversation_id text NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  user_id text NOT NULL,
  role text NOT NULL DEFAULT 'member',
  joined_at timestamptz NOT NULL DEFAULT now(),
  last_read_at timestamptz,
  is_archived boolean NOT NULL DEFAULT false,
  is_muted boolean NOT NULL DEFAULT false,
  is_pinned boolean NOT NULL DEFAULT false,
  cleared_at timestamptz,
  hidden_at timestamptz,
  PRIMARY KEY (conversation_id, user_id)
);

ALTER TABLE public.conversation_participants
  ADD COLUMN IF NOT EXISTS role text NOT NULL DEFAULT 'member',
  ADD COLUMN IF NOT EXISTS joined_at timestamptz NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS last_read_at timestamptz,
  ADD COLUMN IF NOT EXISTS is_archived boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS is_muted boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS is_pinned boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS cleared_at timestamptz,
  ADD COLUMN IF NOT EXISTS hidden_at timestamptz;

-- Drop overly strict user_id foreign key if it exists so offline-synced users never fail inserts
DO $$
DECLARE
  fk_name text;
BEGIN
  SELECT tc.constraint_name INTO fk_name
  FROM information_schema.table_constraints tc
  JOIN information_schema.key_column_usage kcu
    ON tc.constraint_name = kcu.constraint_name
   AND tc.table_schema = kcu.table_schema
  WHERE tc.table_schema = 'public'
    AND tc.table_name = 'conversation_participants'
    AND tc.constraint_type = 'FOREIGN KEY'
    AND kcu.column_name = 'user_id'
  LIMIT 1;

  IF fk_name IS NOT NULL THEN
    EXECUTE format('ALTER TABLE public.conversation_participants DROP CONSTRAINT %I', fk_name);
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_conv_participants_user_active
  ON public.conversation_participants (user_id)
  WHERE hidden_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_conv_participants_conv
  ON public.conversation_participants (conversation_id);

-- 4. MESSAGES TABLE UPGRADE (Replies, Attachments, Edit/Unsend, Sender Metadata)
CREATE TABLE IF NOT EXISTS public.messages (
  id text PRIMARY KEY,
  conversation_id text NOT NULL,
  sender_id text NOT NULL,
  text text,
  content text,
  attachment_url text,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS sender_name text,
  ADD COLUMN IF NOT EXISTS sender_role text,
  ADD COLUMN IF NOT EXISTS message_type text NOT NULL DEFAULT 'text',
  ADD COLUMN IF NOT EXISTS attachment_name text,
  ADD COLUMN IF NOT EXISTS attachment_size integer,
  ADD COLUMN IF NOT EXISTS reply_to_id text,
  ADD COLUMN IF NOT EXISTS reply_preview_text text,
  ADD COLUMN IF NOT EXISTS reply_sender_name text,
  ADD COLUMN IF NOT EXISTS edited_at timestamptz,
  ADD COLUMN IF NOT EXISTS deleted_at timestamptz,
  ADD COLUMN IF NOT EXISTS metadata_json jsonb;

CREATE INDEX IF NOT EXISTS idx_messages_conversation_created
  ON public.messages (conversation_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_messages_sender
  ON public.messages (sender_id);

-- 5. MESSAGE REACTIONS TABLE (Messenger-Style Emoji Reactions)
CREATE TABLE IF NOT EXISTS public.message_reactions (
  id text PRIMARY KEY,
  message_id text NOT NULL,
  conversation_id text NOT NULL,
  user_id text NOT NULL,
  emoji text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_message_reaction_user_emoji UNIQUE (message_id, user_id, emoji)
);

CREATE INDEX IF NOT EXISTS idx_message_reactions_conv
  ON public.message_reactions (conversation_id, message_id);

-- 6. NOTIFICATIONS TABLE ENSURE (Cross-Device Chat Alerts)
CREATE TABLE IF NOT EXISTS public.notifications (
  id text PRIMARY KEY,
  user_id text NOT NULL,
  type text NOT NULL,
  title text NOT NULL,
  message text NOT NULL,
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  related_id text,
  target_route text,
  subject_id integer,
  actor_id text,
  actor_name text
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_created
  ON public.notifications (user_id, created_at DESC);

-- 7. TRIGGER: Auto-update conversation last_message summary on message insert
CREATE OR REPLACE FUNCTION public.fn_update_conversation_last_message()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE public.conversations
  SET
    last_message_id = NEW.id,
    last_message_text = COALESCE(
      NULLIF(NEW.text, ''),
      NULLIF(NEW.content, ''),
      CASE
        WHEN NEW.message_type = 'image' THEN 'Sent an image'
        WHEN NEW.message_type = 'file' THEN COALESCE('Sent a file: ' || NEW.attachment_name, 'Sent a file')
        ELSE ''
      END
    ),
    last_message_sender_id = NEW.sender_id,
    last_message_sender_name = NEW.sender_name,
    last_message_at = NEW.created_at,
    updated_at = GREATEST(COALESCE(updated_at, NEW.created_at), NEW.created_at)
  WHERE id = NEW.conversation_id;

  -- Un-hide conversation for all participants when a new message arrives
  UPDATE public.conversation_participants
  SET hidden_at = NULL
  WHERE conversation_id = NEW.conversation_id
    AND hidden_at IS NOT NULL;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_messages_update_conversation ON public.messages;
CREATE TRIGGER trg_messages_update_conversation
  AFTER INSERT ON public.messages
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_update_conversation_last_message();

-- 8. BACKFILL LAST MESSAGE FOR EXISTING CONVERSATIONS
UPDATE public.conversations c
SET
  last_message_id = m.id,
  last_message_text = COALESCE(NULLIF(m.text, ''), m.content),
  last_message_sender_id = m.sender_id,
  last_message_at = m.created_at,
  updated_at = COALESCE(m.created_at, c.created_at, now())
FROM (
  SELECT DISTINCT ON (conversation_id)
    id, conversation_id, sender_id, text, content, created_at
  FROM public.messages
  ORDER BY conversation_id, created_at DESC
) m
WHERE c.id = m.conversation_id
  AND c.last_message_id IS NULL;

-- 9. ENABLE REALTIME REPLICATION ON ALL CHAT TABLES (Idempotent)
DO $$
DECLARE
  tbl text;
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'conversations',
    'conversation_participants',
    'messages',
    'message_reactions',
    'notifications'
  ]
  LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = tbl
    ) THEN
      EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', tbl);
    END IF;
  END LOOP;
END $$;

-- Ensure REPLICA IDENTITY FULL so UPDATE/DELETE Realtime payloads include full filter columns
ALTER TABLE public.conversations REPLICA IDENTITY FULL;
ALTER TABLE public.conversation_participants REPLICA IDENTITY FULL;
ALTER TABLE public.messages REPLICA IDENTITY FULL;
ALTER TABLE public.message_reactions REPLICA IDENTITY FULL;

-- 10. ROW LEVEL SECURITY POLICIES (Aligned with AIRAMP institutional custom-auth architecture)
-- NOTE: AIRAMP uses institutional ID/password auth with the Supabase publishable key.
-- If migrating to Supabase Auth JWTs later, tighten USING/WITH CHECK to auth.uid()::text.
DO $$
DECLARE
  tbl text;
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'conversations',
    'conversation_participants',
    'messages',
    'message_reactions',
    'notifications'
  ]
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', tbl);
    EXECUTE format('DROP POLICY IF EXISTS "airamp_chat_allow_all_%s" ON public.%I', tbl, tbl);
    EXECUTE format(
      'CREATE POLICY "airamp_chat_allow_all_%s" ON public.%I FOR ALL TO anon, authenticated USING (true) WITH CHECK (true)',
      tbl, tbl
    );
  END LOOP;
END $$;
