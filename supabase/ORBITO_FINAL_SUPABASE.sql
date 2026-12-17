-- ==============================================================================
-- ORBITO: COMPLETE FROM-SCRATCH SUPABASE BOOTSTRAP SCRIPT
-- ==============================================================================
-- Paste this entire file into a brand-new Supabase project's SQL Editor and click Run.
-- Safe & idempotent: can be executed cleanly on a fresh database or re-run later.
--
-- Covers:
--   1. All 13 synced public tables & latest feature columns:
--      profiles, user_preferences, habits, habit_completions, goals, tasks,
--      morning_startups, evening_shutdowns, folders, notes, focus_sessions,
--      ai_analysis_reports, vault_files
--   2. Automatic auth.users profile/preferences provisioning + updated_at triggers
--   3. Composite & FK/RLS performance indexes
--   4. Strict Row Level Security (TO authenticated + cached (SELECT auth.uid()))
--   5. Private `orbito-vault` Storage bucket (25 MB limit) & per-user folder policies
--   6. Supabase Realtime publication enrollment + REPLICA IDENTITY FULL
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ------------------------------------------------------------------------------
-- 1. TRIGGER HELPER FUNCTIONS
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    INSERT INTO public.profiles (id, email, display_name)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(
            NULLIF(NEW.raw_user_meta_data->>'display_name', ''),
            NULLIF(split_part(COALESCE(NEW.email, ''), '@', 1), ''),
            'Explorer'
        )
    )
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO public.user_preferences (user_id)
    VALUES (NEW.id)
    ON CONFLICT (user_id) DO NOTHING;

    RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;

-- ------------------------------------------------------------------------------
-- 2. TABLES
-- ------------------------------------------------------------------------------

-- 2.1 User Profiles
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    display_name TEXT NOT NULL DEFAULT 'Explorer',
    avatar_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2.2 User Preferences
CREATE TABLE IF NOT EXISTS public.user_preferences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL UNIQUE DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    preferred_startup_time TEXT NOT NULL DEFAULT '07:30',
    preferred_shutdown_time TEXT NOT NULL DEFAULT '21:30',
    theme_mode TEXT NOT NULL DEFAULT 'dark',
    visual_theme TEXT NOT NULL DEFAULT 'spatial',
    daily_focus_quota_mins INT NOT NULL DEFAULT 120,
    weekly_focus_quota_mins INT NOT NULL DEFAULT 600,
    focus_rhyme_style TEXT NOT NULL DEFAULT 'executive',
    custom_focus_rhyme TEXT,
    auto_start_break_after_alarm BOOLEAN NOT NULL DEFAULT FALSE,
    enable_notifications BOOLEAN NOT NULL DEFAULT TRUE,
    onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
    weekday_capacity_hours DOUBLE PRECISION NOT NULL DEFAULT 5.0,
    weekend_capacity_hours DOUBLE PRECISION NOT NULL DEFAULT 2.5,
    weekend_recharge_mode BOOLEAN NOT NULL DEFAULT TRUE,
    sync_conflict_strategy TEXT NOT NULL DEFAULT 'last_write_wins',
    ui_density TEXT NOT NULL DEFAULT 'cozy',
    vacation_mode_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    vacation_start_date TEXT,
    vacation_end_date TEXT,
    web_push_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    active_focus_handoff JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.user_preferences
    ADD COLUMN IF NOT EXISTS visual_theme TEXT NOT NULL DEFAULT 'spatial',
    ADD COLUMN IF NOT EXISTS daily_focus_quota_mins INT NOT NULL DEFAULT 120,
    ADD COLUMN IF NOT EXISTS weekly_focus_quota_mins INT NOT NULL DEFAULT 600,
    ADD COLUMN IF NOT EXISTS focus_rhyme_style TEXT NOT NULL DEFAULT 'executive',
    ADD COLUMN IF NOT EXISTS custom_focus_rhyme TEXT,
    ADD COLUMN IF NOT EXISTS auto_start_break_after_alarm BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS weekday_capacity_hours DOUBLE PRECISION NOT NULL DEFAULT 5.0,
    ADD COLUMN IF NOT EXISTS weekend_capacity_hours DOUBLE PRECISION NOT NULL DEFAULT 2.5,
    ADD COLUMN IF NOT EXISTS weekend_recharge_mode BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS sync_conflict_strategy TEXT NOT NULL DEFAULT 'last_write_wins',
    ADD COLUMN IF NOT EXISTS ui_density TEXT NOT NULL DEFAULT 'cozy',
    ADD COLUMN IF NOT EXISTS vacation_mode_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS vacation_start_date TEXT,
    ADD COLUMN IF NOT EXISTS vacation_end_date TEXT,
    ADD COLUMN IF NOT EXISTS web_push_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS active_focus_handoff JSONB;

-- 2.3 Habits
CREATE TABLE IF NOT EXISTS public.habits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    icon_name TEXT NOT NULL DEFAULT 'check_circle',
    color_hex TEXT NOT NULL DEFAULT '#3D5A45',
    category TEXT NOT NULL DEFAULT 'Health',
    frequency_type TEXT NOT NULL DEFAULT 'daily',
    scheduled_days JSONB NOT NULL DEFAULT '[1,2,3,4,5,6,7]'::jsonb,
    target_value INT NOT NULL DEFAULT 1,
    target_unit TEXT NOT NULL DEFAULT 'times',
    priority TEXT NOT NULL DEFAULT 'medium',
    status TEXT NOT NULL DEFAULT 'notStarted',
    pomodoro_minutes INT NOT NULL DEFAULT 25,
    attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
    connected_note_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    stack_order INT NOT NULL DEFAULT 0,
    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date DATE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.habits
    ADD COLUMN IF NOT EXISTS priority TEXT NOT NULL DEFAULT 'medium',
    ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'notStarted',
    ADD COLUMN IF NOT EXISTS pomodoro_minutes INT NOT NULL DEFAULT 25,
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS connected_note_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS stack_order INT NOT NULL DEFAULT 0;

-- 2.4 Habit Completions
CREATE TABLE IF NOT EXISTS public.habit_completions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    habit_id UUID NOT NULL REFERENCES public.habits(id) ON DELETE CASCADE,
    completion_date DATE NOT NULL,
    status TEXT NOT NULL DEFAULT 'completed',
    completed_value INT NOT NULL DEFAULT 1,
    notes TEXT,
    completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_habit_date_user UNIQUE (habit_id, completion_date, user_id)
);

-- 2.5 Goals
CREATE TABLE IF NOT EXISTS public.goals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    timeframe TEXT NOT NULL DEFAULT 'monthly',
    target_date DATE NOT NULL DEFAULT CURRENT_DATE,
    category TEXT NOT NULL DEFAULT 'Personal Growth',
    priority TEXT NOT NULL DEFAULT 'medium',
    status TEXT NOT NULL DEFAULT 'notStarted',
    progress_percentage INT NOT NULL DEFAULT 0,
    current_value DOUBLE PRECISION NOT NULL DEFAULT 0,
    target_value DOUBLE PRECISION NOT NULL DEFAULT 100,
    target_unit TEXT NOT NULL DEFAULT '%',
    check_in_dates JSONB NOT NULL DEFAULT '[]'::jsonb,
    milestones JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.goals
    ADD COLUMN IF NOT EXISTS current_value DOUBLE PRECISION NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS target_value DOUBLE PRECISION NOT NULL DEFAULT 100,
    ADD COLUMN IF NOT EXISTS target_unit TEXT NOT NULL DEFAULT '%',
    ADD COLUMN IF NOT EXISTS check_in_dates JSONB NOT NULL DEFAULT '[]'::jsonb;

-- 2.6 Tasks (Daily & Weekly Planner)
CREATE TABLE IF NOT EXISTS public.tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    priority TEXT NOT NULL DEFAULT 'medium',
    status TEXT NOT NULL DEFAULT 'notStarted',
    planned_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_time TEXT,
    estimated_duration_minutes INT NOT NULL DEFAULT 30,
    actual_duration_minutes INT,
    postponed_count INT NOT NULL DEFAULT 0,
    category TEXT NOT NULL DEFAULT 'General',
    is_top_priority BOOLEAN NOT NULL DEFAULT FALSE,
    url_link TEXT,
    subtasks JSONB NOT NULL DEFAULT '[]'::jsonb,
    connected_goal_id UUID REFERENCES public.goals(id) ON DELETE SET NULL,
    connected_note_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
    pomodoro_minutes INT NOT NULL DEFAULT 25,
    stack_order INT NOT NULL DEFAULT 0,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.tasks
    ADD COLUMN IF NOT EXISTS due_time TEXT,
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS pomodoro_minutes INT NOT NULL DEFAULT 25,
    ADD COLUMN IF NOT EXISTS stack_order INT NOT NULL DEFAULT 0;

-- 2.7 Morning Startups
CREATE TABLE IF NOT EXISTS public.morning_startups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    routine_date DATE NOT NULL,
    intention TEXT,
    top_priority_task_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_completed BOOLEAN NOT NULL DEFAULT FALSE,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_morning_date_user UNIQUE (routine_date, user_id)
);

ALTER TABLE public.morning_startups
    ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- 2.8 Evening Shutdowns
CREATE TABLE IF NOT EXISTS public.evening_shutdowns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    routine_date DATE NOT NULL,
    biggest_achievement TEXT,
    challenges_faced TEXT,
    lessons_learned TEXT,
    gratitude TEXT,
    tomorrow_intention TEXT,
    tomorrow_priority_task_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_completed BOOLEAN NOT NULL DEFAULT FALSE,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_evening_date_user UNIQUE (routine_date, user_id)
);

ALTER TABLE public.evening_shutdowns
    ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- 2.9 Knowledge Base Folders
CREATE TABLE IF NOT EXISTS public.folders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    parent_id UUID REFERENCES public.folders(id) ON DELETE CASCADE,
    color_hex TEXT NOT NULL DEFAULT '#3D5A45',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2.10 Knowledge Base Notes
CREATE TABLE IF NOT EXISTS public.notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    content TEXT NOT NULL DEFAULT '',
    note_type TEXT NOT NULL DEFAULT 'quickNote',
    folder_id UUID REFERENCES public.folders(id) ON DELETE SET NULL,
    tags JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
    is_archived BOOLEAN NOT NULL DEFAULT FALSE,
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    connected_task_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    connected_goal_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    connected_habit_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    backlink_note_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2.11 Focus Centre Sessions
CREATE TABLE IF NOT EXISTS public.focus_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    mode TEXT NOT NULL DEFAULT 'pomodoro',
    sub_mode TEXT NOT NULL DEFAULT 'pomodoroCycle',
    focus_category TEXT NOT NULL DEFAULT 'Deep Work',
    task_title TEXT NOT NULL,
    connected_task_id UUID,
    planned_duration_seconds INT NOT NULL DEFAULT 1500,
    actual_duration_seconds INT NOT NULL DEFAULT 1500,
    pomodoro_rounds_completed INT NOT NULL DEFAULT 1,
    achieved_tag_id TEXT NOT NULL,
    achieved_tag_name TEXT NOT NULL,
    xp_earned INT NOT NULL DEFAULT 25,
    session_date DATE NOT NULL DEFAULT CURRENT_DATE,
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    is_completed BOOLEAN NOT NULL DEFAULT TRUE,
    focus_quality TEXT
);

ALTER TABLE public.focus_sessions
    ADD COLUMN IF NOT EXISTS focus_quality TEXT;

-- 2.12 AI Insights & Retrospective Reports
CREATE TABLE IF NOT EXISTS public.ai_analysis_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    key_observations JSONB NOT NULL DEFAULT '[]'::jsonb,
    what_is_working JSONB NOT NULL DEFAULT '[]'::jsonb,
    friction_points JSONB NOT NULL DEFAULT '[]'::jsonb,
    recommended_adjustments JSONB NOT NULL DEFAULT '[]'::jsonb,
    raw_summary TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2.13 Cross-Device File Vault Metadata
CREATE TABLE IF NOT EXISTS public.vault_files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    file_name TEXT NOT NULL,
    mime_type TEXT NOT NULL DEFAULT 'application/octet-stream',
    size_bytes BIGINT NOT NULL DEFAULT 0,
    category TEXT NOT NULL DEFAULT 'General',
    storage_path TEXT NOT NULL,
    inline_b64 TEXT,
    is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 3. TRIGGERS (Auth Provisioning & Updated-At Timestamps)
-- ------------------------------------------------------------------------------
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_user_preferences_updated_at ON public.user_preferences;
CREATE TRIGGER trg_user_preferences_updated_at BEFORE UPDATE ON public.user_preferences
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_habits_updated_at ON public.habits;
CREATE TRIGGER trg_habits_updated_at BEFORE UPDATE ON public.habits
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_goals_updated_at ON public.goals;
CREATE TRIGGER trg_goals_updated_at BEFORE UPDATE ON public.goals
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_tasks_updated_at ON public.tasks;
CREATE TRIGGER trg_tasks_updated_at BEFORE UPDATE ON public.tasks
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_morning_startups_updated_at ON public.morning_startups;
CREATE TRIGGER trg_morning_startups_updated_at BEFORE UPDATE ON public.morning_startups
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_evening_shutdowns_updated_at ON public.evening_shutdowns;
CREATE TRIGGER trg_evening_shutdowns_updated_at BEFORE UPDATE ON public.evening_shutdowns
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_notes_updated_at ON public.notes;
CREATE TRIGGER trg_notes_updated_at BEFORE UPDATE ON public.notes
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_vault_files_updated_at ON public.vault_files;
CREATE TRIGGER trg_vault_files_updated_at BEFORE UPDATE ON public.vault_files
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ------------------------------------------------------------------------------
-- 4. COMPOSITE, FOREIGN-KEY & RLS PERFORMANCE INDEXES
-- ------------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_user_preferences_user ON public.user_preferences(user_id);
CREATE INDEX IF NOT EXISTS idx_habits_user_active ON public.habits(user_id, is_active);
CREATE INDEX IF NOT EXISTS idx_habit_completions_user_date ON public.habit_completions(user_id, completion_date);
CREATE INDEX IF NOT EXISTS idx_habit_completions_habit ON public.habit_completions(habit_id);
CREATE INDEX IF NOT EXISTS idx_goals_user_timeframe ON public.goals(user_id, timeframe, target_date);
CREATE INDEX IF NOT EXISTS idx_tasks_user_date ON public.tasks(user_id, planned_date);
CREATE INDEX IF NOT EXISTS idx_tasks_user_status ON public.tasks(user_id, status);
CREATE INDEX IF NOT EXISTS idx_tasks_connected_goal ON public.tasks(connected_goal_id);
CREATE INDEX IF NOT EXISTS idx_morning_startups_user_date ON public.morning_startups(user_id, routine_date);
CREATE INDEX IF NOT EXISTS idx_evening_shutdowns_user_date ON public.evening_shutdowns(user_id, routine_date);
CREATE INDEX IF NOT EXISTS idx_folders_user_parent ON public.folders(user_id, parent_id);
CREATE INDEX IF NOT EXISTS idx_folders_parent ON public.folders(parent_id);
CREATE INDEX IF NOT EXISTS idx_notes_user_updated ON public.notes(user_id, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_notes_folder ON public.notes(folder_id);
CREATE INDEX IF NOT EXISTS idx_focus_sessions_user_date ON public.focus_sessions(user_id, session_date);
CREATE INDEX IF NOT EXISTS idx_ai_reports_user_created ON public.ai_analysis_reports(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_vault_files_user_updated ON public.vault_files(user_id, updated_at DESC);

-- ------------------------------------------------------------------------------
-- 5. DATA API GRANTS & STRICT ROW LEVEL SECURITY (RLS)
-- ------------------------------------------------------------------------------
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON
    public.profiles,
    public.user_preferences,
    public.habits,
    public.habit_completions,
    public.goals,
    public.tasks,
    public.morning_startups,
    public.evening_shutdowns,
    public.folders,
    public.notes,
    public.focus_sessions,
    public.ai_analysis_reports,
    public.vault_files
TO authenticated;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habit_completions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.morning_startups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evening_shutdowns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.folders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.focus_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_analysis_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vault_files ENABLE ROW LEVEL SECURITY;

-- Profiles (owned by id)
DROP POLICY IF EXISTS "Users can access own profile" ON public.profiles;
CREATE POLICY "Users can access own profile" ON public.profiles
    FOR ALL
    TO authenticated
    USING ((SELECT auth.uid()) = id)
    WITH CHECK ((SELECT auth.uid()) = id);

-- User-owned tables (owned by user_id)
DROP POLICY IF EXISTS "Users can access own preferences" ON public.user_preferences;
CREATE POLICY "Users can access own preferences" ON public.user_preferences
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own habits" ON public.habits;
CREATE POLICY "Users can access own habits" ON public.habits
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own completions" ON public.habit_completions;
CREATE POLICY "Users can access own completions" ON public.habit_completions
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own goals" ON public.goals;
CREATE POLICY "Users can access own goals" ON public.goals
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own tasks" ON public.tasks;
CREATE POLICY "Users can access own tasks" ON public.tasks
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own morning startups" ON public.morning_startups;
CREATE POLICY "Users can access own morning startups" ON public.morning_startups
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own evening shutdowns" ON public.evening_shutdowns;
CREATE POLICY "Users can access own evening shutdowns" ON public.evening_shutdowns
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own folders" ON public.folders;
CREATE POLICY "Users can access own folders" ON public.folders
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own notes" ON public.notes;
CREATE POLICY "Users can access own notes" ON public.notes
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own focus sessions" ON public.focus_sessions;
CREATE POLICY "Users can access own focus sessions" ON public.focus_sessions
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own ai reports" ON public.ai_analysis_reports;
CREATE POLICY "Users can access own ai reports" ON public.ai_analysis_reports
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Users can access own vault files" ON public.vault_files;
CREATE POLICY "Users can access own vault files" ON public.vault_files
    FOR ALL TO authenticated
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- ------------------------------------------------------------------------------
-- 6. PRIVATE STORAGE BUCKET (`orbito-vault`) & PER-USER FOLDER POLICIES
-- ------------------------------------------------------------------------------
-- Orbito stores vault files at `<auth.uid()>/<doc_id>/<sanitized_filename>`
-- with `upsert: true`, which requires SELECT + INSERT + UPDATE + DELETE policies.
INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('orbito-vault', 'orbito-vault', FALSE, 26214400)
ON CONFLICT (id) DO UPDATE
SET public = FALSE,
    file_size_limit = 26214400;

DROP POLICY IF EXISTS "Vault users read own objects" ON storage.objects;
CREATE POLICY "Vault users read own objects"
    ON storage.objects FOR SELECT
    TO authenticated
    USING (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

DROP POLICY IF EXISTS "Vault users upload own objects" ON storage.objects;
CREATE POLICY "Vault users upload own objects"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

DROP POLICY IF EXISTS "Vault users update own objects" ON storage.objects;
CREATE POLICY "Vault users update own objects"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    )
    WITH CHECK (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

DROP POLICY IF EXISTS "Vault users delete own objects" ON storage.objects;
CREATE POLICY "Vault users delete own objects"
    ON storage.objects FOR DELETE
    TO authenticated
    USING (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

-- ------------------------------------------------------------------------------
-- 7. SUPABASE REALTIME PUBLICATION & REPLICA IDENTITY (IDEMPOTENT)
-- ------------------------------------------------------------------------------
-- REPLICA IDENTITY FULL ensures DELETE change payloads retain `user_id`, `id`,
-- `habit_id`, and `completion_date` for filtered cross-device realtime sync.
DO $$
DECLARE
    tbl TEXT;
    sync_tables TEXT[] := ARRAY[
        'profiles',
        'user_preferences',
        'habits',
        'habit_completions',
        'tasks',
        'goals',
        'folders',
        'notes',
        'morning_startups',
        'evening_shutdowns',
        'focus_sessions',
        'ai_analysis_reports',
        'vault_files'
    ];
BEGIN
    FOREACH tbl IN ARRAY sync_tables LOOP
        EXECUTE format('ALTER TABLE public.%I REPLICA IDENTITY FULL', tbl);
        IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime')
           AND NOT EXISTS (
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
