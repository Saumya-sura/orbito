-- Extend Habits & Tasks for Priorities, Statuses, Attachments, Optional Pomodoro & Stack Order
ALTER TABLE IF EXISTS habits
    ADD COLUMN IF NOT EXISTS priority TEXT DEFAULT 'medium',
    ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'not_started',
    ADD COLUMN IF NOT EXISTS pomodoro_minutes INT DEFAULT 25,
    ADD COLUMN IF NOT EXISTS attachments JSONB DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS connected_note_ids JSONB DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS stack_order INT DEFAULT 0;

ALTER TABLE IF EXISTS tasks
    ADD COLUMN IF NOT EXISTS attachments JSONB DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS pomodoro_minutes INT,
    ADD COLUMN IF NOT EXISTS stack_order INT DEFAULT 0;
