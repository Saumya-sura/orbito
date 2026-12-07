-- Adds optional post-session flow quality stamp ('locked_in', 'steady', 'distracted')
ALTER TABLE focus_sessions
    ADD COLUMN IF NOT EXISTS focus_quality TEXT;
