-- ============================================================================
-- ORBITO: FINAL PRODUCTION SUPABASE SCHEMA, STRICT RLS, TRIGGERS & REALTIME
-- Run this single idempotent script in your Supabase SQL Editor.
-- Zero Gemini / AI Edge Functions required. Safe on empty OR existing DBs.
-- ============================================================================

-- 0. Extensions
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Shared Timestamp Trigger Helper
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

-- 2. Profiles
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    display_name TEXT NOT NULL DEFAULT 'Explorer',
    avatar_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.profiles ALTER COLUMN email DROP NOT NULL;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS display_name TEXT NOT NULL DEFAULT 'Explorer';

-- 3. User Preferences (synced across Phone & Browser)
CREATE TABLE IF NOT EXISTS public.user_preferences (
    user_id UUID PRIMARY KEY DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    preferred_startup_time TEXT NOT NULL DEFAULT '07:30',
    preferred_shutdown_time TEXT NOT NULL DEFAULT '21:30',
    theme_mode TEXT NOT NULL DEFAULT 'system',
    daily_focus_quota_mins INT NOT NULL DEFAULT 120,
    weekly_focus_quota_mins INT NOT NULL DEFAULT 600,
    focus_rhyme_style TEXT NOT NULL DEFAULT 'executive',
    custom_focus_rhyme TEXT NOT NULL DEFAULT '',
    auto_start_break_after_alarm BOOLEAN NOT NULL DEFAULT FALSE,
    enable_notifications BOOLEAN NOT NULL DEFAULT TRUE,
    onboarding_completed BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.user_preferences ADD COLUMN IF NOT EXISTS daily_focus_quota_mins INT NOT NULL DEFAULT 120;
ALTER TABLE public.user_preferences ADD COLUMN IF NOT EXISTS weekly_focus_quota_mins INT NOT NULL DEFAULT 600;
ALTER TABLE public.user_preferences ADD COLUMN IF NOT EXISTS focus_rhyme_style TEXT NOT NULL DEFAULT 'executive';
ALTER TABLE public.user_preferences ADD COLUMN IF NOT EXISTS custom_focus_rhyme TEXT NOT NULL DEFAULT '';
ALTER TABLE public.user_preferences ADD COLUMN IF NOT EXISTS auto_start_break_after_alarm BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.user_preferences ADD COLUMN IF NOT EXISTS onboarding_completed BOOLEAN NOT NULL DEFAULT TRUE;

-- Ensure time fields accept 'HH:mm' text cleanly if upgrading from TIME columns
ALTER TABLE public.user_preferences ALTER COLUMN preferred_startup_time TYPE TEXT USING preferred_startup_time::text;
ALTER TABLE public.user_preferences ALTER COLUMN preferred_shutdown_time TYPE TEXT USING preferred_shutdown_time::text;

-- 4. Habits
CREATE TABLE IF NOT EXISTS public.habits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    icon_name TEXT DEFAULT 'check_circle',
    color_hex TEXT DEFAULT '#3D5A45',
    category TEXT DEFAULT 'Health',
    frequency_type TEXT NOT NULL DEFAULT 'daily',
    scheduled_days JSONB DEFAULT '[1,2,3,4,5,6,7]'::jsonb,
    target_value INT DEFAULT 1,
    target_unit TEXT DEFAULT 'times',
    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date DATE,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. Habit Completions
CREATE TABLE IF NOT EXISTS public.habit_completions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    habit_id UUID NOT NULL REFERENCES public.habits(id) ON DELETE CASCADE,
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    completion_date DATE NOT NULL,
    status TEXT NOT NULL DEFAULT 'completed',
    completed_value INT DEFAULT 1,
    notes TEXT,
    completed_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT uq_habit_date_user UNIQUE (habit_id, completion_date, user_id)
);

-- 6. Tasks (due_time stored as flexible TEXT for planner + NLP compatibility)
CREATE TABLE IF NOT EXISTS public.tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    priority TEXT NOT NULL DEFAULT 'medium',
    status TEXT NOT NULL DEFAULT 'not_started',
    planned_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_time TEXT,
    estimated_duration_minutes INT DEFAULT 30,
    actual_duration_minutes INT,
    postponed_count INT DEFAULT 0,
    category TEXT DEFAULT 'Personal',
    is_top_priority BOOLEAN DEFAULT FALSE,
    url_link TEXT,
    subtasks JSONB DEFAULT '[]'::jsonb,
    connected_goal_id UUID,
    connected_note_ids JSONB DEFAULT '[]'::jsonb,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.tasks ALTER COLUMN due_time TYPE TEXT USING due_time::text;

-- 7. Morning Startups
CREATE TABLE IF NOT EXISTS public.morning_startups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    routine_date DATE NOT NULL,
    intention TEXT,
    top_priority_task_ids JSONB DEFAULT '[]'::jsonb,
    is_completed BOOLEAN DEFAULT FALSE,
    completed_at TIMESTAMPTZ,
    CONSTRAINT uq_morning_date_user UNIQUE (routine_date, user_id)
);

-- 8. Evening Shutdowns
CREATE TABLE IF NOT EXISTS public.evening_shutdowns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    routine_date DATE NOT NULL,
    biggest_achievement TEXT,
    challenges_faced TEXT,
    lessons_learned TEXT,
    gratitude TEXT,
    tomorrow_intention TEXT,
    tomorrow_priority_task_ids JSONB DEFAULT '[]'::jsonb,
    is_completed BOOLEAN DEFAULT FALSE,
    completed_at TIMESTAMPTZ,
    CONSTRAINT uq_evening_date_user UNIQUE (routine_date, user_id)
);

-- 9. Goals
CREATE TABLE IF NOT EXISTS public.goals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    timeframe TEXT NOT NULL DEFAULT 'weekly',
    target_date DATE NOT NULL DEFAULT CURRENT_DATE,
    category TEXT DEFAULT 'Personal Growth',
    priority TEXT DEFAULT 'medium',
    status TEXT DEFAULT 'active',
    progress_percentage INT DEFAULT 0,
    milestones JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 10. Folders & Notes
CREATE TABLE IF NOT EXISTS public.folders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    parent_id UUID REFERENCES public.folders(id) ON DELETE CASCADE,
    color_hex TEXT DEFAULT '#3D5A45',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL DEFAULT 'Untitled Note',
    content TEXT DEFAULT '',
    note_type TEXT DEFAULT 'standard',
    folder_id UUID REFERENCES public.folders(id) ON DELETE SET NULL,
    tags JSONB DEFAULT '[]'::jsonb,
    is_pinned BOOLEAN DEFAULT FALSE,
    is_archived BOOLEAN DEFAULT FALSE,
    is_deleted BOOLEAN DEFAULT FALSE,
    connected_task_ids JSONB DEFAULT '[]'::jsonb,
    connected_goal_ids JSONB DEFAULT '[]'::jsonb,
    connected_habit_ids JSONB DEFAULT '[]'::jsonb,
    backlink_note_ids JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 11. Focus Sessions (Focus Centre & Gamified Tags)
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

-- 12. Insights Analysis Reports (100% deterministic local engine, schema-matched to AiReport.toMap())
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

-- Safely upgrade older ai_analysis_reports schema if previously deployed
ALTER TABLE public.ai_analysis_reports ADD COLUMN IF NOT EXISTS key_observations JSONB NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.ai_analysis_reports ADD COLUMN IF NOT EXISTS what_is_working JSONB NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.ai_analysis_reports ADD COLUMN IF NOT EXISTS friction_points JSONB NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.ai_analysis_reports ADD COLUMN IF NOT EXISTS recommended_adjustments JSONB NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.ai_analysis_reports ADD COLUMN IF NOT EXISTS raw_summary TEXT NOT NULL DEFAULT '';

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='ai_analysis_reports' AND column_name='deterministic_metrics') THEN
        ALTER TABLE public.ai_analysis_reports ALTER COLUMN deterministic_metrics DROP NOT NULL;
    END IF;
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='ai_analysis_reports' AND column_name='observations') THEN
        ALTER TABLE public.ai_analysis_reports ALTER COLUMN observations DROP NOT NULL;
    END IF;
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='ai_analysis_reports' AND column_name='recommendations') THEN
        ALTER TABLE public.ai_analysis_reports ALTER COLUMN recommendations DROP NOT NULL;
    END IF;
END $$;

-- 13. Composite Performance Indexes (scoped by user_id)
CREATE INDEX IF NOT EXISTS idx_habits_user ON public.habits(user_id);
CREATE INDEX IF NOT EXISTS idx_completions_user_date ON public.habit_completions(user_id, completion_date);
CREATE INDEX IF NOT EXISTS idx_tasks_user_date ON public.tasks(user_id, planned_date);
CREATE INDEX IF NOT EXISTS idx_goals_user ON public.goals(user_id);
CREATE INDEX IF NOT EXISTS idx_notes_user ON public.notes(user_id);
CREATE INDEX IF NOT EXISTS idx_morning_user_date ON public.morning_startups(user_id, routine_date);
CREATE INDEX IF NOT EXISTS idx_evening_user_date ON public.evening_shutdowns(user_id, routine_date);
CREATE INDEX IF NOT EXISTS idx_focus_sessions_user_date ON public.focus_sessions(user_id, session_date);
CREATE INDEX IF NOT EXISTS idx_ai_reports_user_created ON public.ai_analysis_reports(user_id, created_at DESC);

-- 14. Auto-update `updated_at` triggers
DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['profiles', 'user_preferences', 'habits', 'tasks', 'goals', 'notes']
    LOOP
        EXECUTE format('DROP TRIGGER IF EXISTS trg_%s_updated_at ON public.%I', t, t);
        EXECUTE format('CREATE TRIGGER trg_%s_updated_at BEFORE UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.set_updated_at()', t, t);
    END LOOP;
END $$;

-- 15. Auto-provision profile + preferences on signup (including guest auth)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    derived_name TEXT;
BEGIN
    derived_name := COALESCE(
        NULLIF(trim(NEW.raw_user_meta_data ->> 'display_name'), ''),
        NULLIF(split_part(COALESCE(NEW.email, ''), '@', 1), ''),
        'Explorer'
    );

    INSERT INTO public.profiles (id, email, display_name)
    VALUES (NEW.id, NEW.email, derived_name)
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO public.user_preferences (user_id)
    VALUES (NEW.id)
    ON CONFLICT (user_id) DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 16. Strict Multi-Account Row-Level Security (RLS)
-- Guarantees Account 1 and Account 2 can NEVER read, edit, or delete each other's rows.
REVOKE ALL ON SCHEMA public FROM anon;
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.habit_completions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.morning_startups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.evening_shutdowns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.folders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.focus_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ai_analysis_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can access own profile" ON public.profiles;
CREATE POLICY "Users can access own profile"
    ON public.profiles FOR ALL TO authenticated
    USING ((select auth.uid()) = id)
    WITH CHECK ((select auth.uid()) = id);

DO $$
DECLARE
    tbl TEXT;
BEGIN
    FOREACH tbl IN ARRAY ARRAY[
        'user_preferences',
        'habits',
        'habit_completions',
        'tasks',
        'morning_startups',
        'evening_shutdowns',
        'goals',
        'folders',
        'notes',
        'focus_sessions',
        'ai_analysis_reports'
    ]
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS "Users own %s" ON public.%I', tbl, tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Users can access own %s" ON public.%I', tbl, tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Users can access own completions" ON public.%I', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Users can access own preferences" ON public.%I', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Users can access own morning startups" ON public.%I', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Users can access own evening shutdowns" ON public.%I', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Users can access own focus sessions" ON public.%I', tbl);
        EXECUTE format('DROP POLICY IF EXISTS "Users can access own ai reports" ON public.%I', tbl);

        EXECUTE format(
            'CREATE POLICY "Strict own rows on %s" ON public.%I FOR ALL TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id)',
            tbl,
            tbl
        );
    END LOOP;
END $$;

-- 17. Enable Instant Cross-Device Realtime (Mobile App <-> Browser for same account)
DO $$
DECLARE
    rt TEXT;
BEGIN
    FOREACH rt IN ARRAY ARRAY[
        'profiles',
        'user_preferences',
        'habits',
        'habit_completions',
        'tasks',
        'morning_startups',
        'evening_shutdowns',
        'goals',
        'notes',
        'focus_sessions',
        'ai_analysis_reports'
    ]
    LOOP
        EXECUTE format('ALTER TABLE public.%I REPLICA IDENTITY FULL', rt);
        BEGIN
            EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', rt);
        EXCEPTION
            WHEN duplicate_object THEN NULL;
            WHEN undefined_object THEN NULL;
        END;
    END LOOP;
END $$;
