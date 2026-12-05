-- ORBITO: FOCUS CENTRE SESSIONS & GAMIFICATION MIGRATION
-- Creates focus_sessions table with composite user/date indexing and cached RLS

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

CREATE INDEX IF NOT EXISTS idx_focus_sessions_user_date
    ON focus_sessions(user_id, session_date);

ALTER TABLE focus_sessions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can access own focus sessions" ON focus_sessions;
CREATE POLICY "Users can access own focus sessions"
    ON focus_sessions
    FOR ALL
    USING ((select auth.uid()) = user_id)
    WITH CHECK ((select auth.uid()) = user_id);
