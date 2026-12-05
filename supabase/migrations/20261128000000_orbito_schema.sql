-- ORBITO: PERSONAL LIFE MANAGEMENT SYSTEM
-- PostgreSQL Schema & Database Migration with Row Level Security (RLS)

-- 1. Profiles
CREATE TABLE IF NOT EXISTS profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT NOT NULL,
    display_name TEXT,
    avatar_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. User Preferences
CREATE TABLE IF NOT EXISTS user_preferences (
    user_id UUID PRIMARY KEY DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    preferred_startup_time TIME DEFAULT '07:30:00',
    preferred_shutdown_time TIME DEFAULT '21:30:00',
    theme_mode TEXT DEFAULT 'system',
    enable_notifications BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Habits
CREATE TABLE IF NOT EXISTS habits (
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

-- 4. Habit Completions (One record per habit per calendar date per user)
CREATE TABLE IF NOT EXISTS habit_completions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    habit_id UUID NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    completion_date DATE NOT NULL,
    status TEXT NOT NULL DEFAULT 'completed',
    completed_value INT DEFAULT 1,
    notes TEXT,
    completed_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT uq_habit_date_user UNIQUE (habit_id, completion_date, user_id)
);

-- 5. Tasks
CREATE TABLE IF NOT EXISTS tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    priority TEXT NOT NULL DEFAULT 'medium',
    status TEXT NOT NULL DEFAULT 'not_started',
    planned_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_time TIME,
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

-- 6. Morning Startups
CREATE TABLE IF NOT EXISTS morning_startups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    routine_date DATE NOT NULL,
    intention TEXT,
    top_priority_task_ids JSONB DEFAULT '[]'::jsonb,
    is_completed BOOLEAN DEFAULT FALSE,
    completed_at TIMESTAMPTZ,
    CONSTRAINT uq_morning_date_user UNIQUE (routine_date, user_id)
);

-- 7. Evening Shutdowns
CREATE TABLE IF NOT EXISTS evening_shutdowns (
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

-- 8. Goals (Weekly and Monthly)
CREATE TABLE IF NOT EXISTS goals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT,
    timeframe TEXT NOT NULL, -- 'weekly' or 'monthly'
    target_date DATE NOT NULL,
    category TEXT DEFAULT 'Personal Growth',
    priority TEXT DEFAULT 'medium',
    status TEXT DEFAULT 'active',
    progress_percentage INT DEFAULT 0,
    milestones JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 9. Folders & Notes (Second Brain)
CREATE TABLE IF NOT EXISTS folders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    parent_id UUID REFERENCES folders(id) ON DELETE CASCADE,
    color_hex TEXT DEFAULT '#3D5A45',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL DEFAULT 'Untitled Note',
    content TEXT DEFAULT '',
    note_type TEXT DEFAULT 'standard',
    folder_id UUID REFERENCES folders(id) ON DELETE SET NULL,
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

-- 10. AI Analysis Reports
CREATE TABLE IF NOT EXISTS ai_analysis_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    report_type TEXT NOT NULL DEFAULT 'weekly',
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    deterministic_metrics JSONB NOT NULL,
    observations JSONB NOT NULL,
    recommendations JSONB NOT NULL,
    raw_ai_summary TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_habits_user ON habits(user_id);
CREATE INDEX IF NOT EXISTS idx_completions_user_date ON habit_completions(user_id, completion_date);
CREATE INDEX IF NOT EXISTS idx_tasks_user_date ON tasks(user_id, planned_date);
CREATE INDEX IF NOT EXISTS idx_notes_user ON notes(user_id);
CREATE INDEX IF NOT EXISTS idx_goals_user ON goals(user_id);

-- Row Level Security (RLS) Enablement
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE habits ENABLE ROW LEVEL SECURITY;
ALTER TABLE habit_completions ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE morning_startups ENABLE ROW LEVEL SECURITY;
ALTER TABLE evening_shutdowns ENABLE ROW LEVEL SECURITY;
ALTER TABLE goals ENABLE ROW LEVEL SECURITY;
ALTER TABLE folders ENABLE ROW LEVEL SECURITY;
ALTER TABLE notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE ai_analysis_reports ENABLE ROW LEVEL SECURITY;

-- Security Policies (Users can ONLY view and modify their own data)
CREATE POLICY "Users can access own profile" ON profiles FOR ALL USING (auth.uid() = id);
CREATE POLICY "Users can access own preferences" ON user_preferences FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own habits" ON habits FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own completions" ON habit_completions FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own tasks" ON tasks FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own morning startups" ON morning_startups FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own evening shutdowns" ON evening_shutdowns FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own goals" ON goals FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own folders" ON folders FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own notes" ON notes FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Users can access own ai reports" ON ai_analysis_reports FOR ALL USING (auth.uid() = user_id);

-- 11. Focus Sessions (Focus Centre & Gamified Tags)
CREATE TABLE IF NOT EXISTS focus_sessions (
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
    is_completed BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE INDEX IF NOT EXISTS idx_focus_sessions_user_date ON focus_sessions(user_id, session_date);
ALTER TABLE focus_sessions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can access own focus sessions" ON focus_sessions FOR ALL USING ((select auth.uid()) = user_id);
