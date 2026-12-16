-- Add user_preferences.visual_theme to sync Orbito's Option 3..12 visual theme studio across devices
ALTER TABLE public.user_preferences
  ADD COLUMN IF NOT EXISTS visual_theme TEXT NOT NULL DEFAULT 'spatial';
