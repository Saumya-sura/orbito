-- Goal achievement tracking + 19 power-feature schema parity migration

ALTER TABLE public.goals
  ADD COLUMN IF NOT EXISTS current_value DOUBLE PRECISION DEFAULT 0,
  ADD COLUMN IF NOT EXISTS target_value DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS target_unit TEXT DEFAULT '',
  ADD COLUMN IF NOT EXISTS check_in_dates JSONB DEFAULT '[]'::jsonb;

ALTER TABLE public.user_preferences
  ADD COLUMN IF NOT EXISTS ui_density TEXT DEFAULT 'cozy',
  ADD COLUMN IF NOT EXISTS vacation_mode_enabled BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS vacation_start_date TEXT,
  ADD COLUMN IF NOT EXISTS vacation_end_date TEXT,
  ADD COLUMN IF NOT EXISTS web_push_enabled BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS active_focus_handoff JSONB;
