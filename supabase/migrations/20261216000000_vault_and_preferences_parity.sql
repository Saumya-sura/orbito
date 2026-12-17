-- ORBITO: CROSS-DEVICE DOCUMENT VAULT, DAYPART TEXT COMPATIBILITY & PREFERENCES PARITY
-- 1. Allow DayPart named slots ('morning', 'afternoon', 'evening', 'night') alongside clock strings in tasks.due_time
ALTER TABLE IF EXISTS public.tasks
    ALTER COLUMN due_time TYPE TEXT USING due_time::TEXT;

-- 2. Sync full user_preferences fields across Web & Android
ALTER TABLE IF EXISTS public.user_preferences
    ADD COLUMN IF NOT EXISTS visual_theme TEXT NOT NULL DEFAULT 'spatial',
    ADD COLUMN IF NOT EXISTS daily_focus_quota_mins INT NOT NULL DEFAULT 120,
    ADD COLUMN IF NOT EXISTS weekly_focus_quota_mins INT NOT NULL DEFAULT 600,
    ADD COLUMN IF NOT EXISTS focus_rhyme_style TEXT NOT NULL DEFAULT 'executive',
    ADD COLUMN IF NOT EXISTS custom_focus_rhyme TEXT NOT NULL DEFAULT '',
    ADD COLUMN IF NOT EXISTS auto_start_break_after_alarm BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS weekday_capacity_hours DOUBLE PRECISION NOT NULL DEFAULT 5.0,
    ADD COLUMN IF NOT EXISTS weekend_capacity_hours DOUBLE PRECISION NOT NULL DEFAULT 2.5,
    ADD COLUMN IF NOT EXISTS weekend_recharge_mode BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS sync_conflict_strategy TEXT NOT NULL DEFAULT 'last_write_wins';

-- 3. Secure Cross-Device Document & PDF Vault metadata table
CREATE TABLE IF NOT EXISTS public.vault_files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    file_name TEXT NOT NULL,
    mime_type TEXT NOT NULL DEFAULT 'application/octet-stream',
    size_bytes BIGINT NOT NULL DEFAULT 0,
    category TEXT NOT NULL DEFAULT 'Document',
    storage_path TEXT NOT NULL,
    inline_b64 TEXT,
    is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_vault_files_user_updated
    ON public.vault_files(user_id, updated_at DESC);

ALTER TABLE public.vault_files ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users manage own vault files" ON public.vault_files;
CREATE POLICY "Users manage own vault files"
    ON public.vault_files
    FOR ALL
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

-- 4. Private Supabase Storage bucket 'orbito-vault' with strict per-user prefix isolation
INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('orbito-vault', 'orbito-vault', FALSE, 26214400)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Orbito Vault read own folder" ON storage.objects;
CREATE POLICY "Orbito Vault read own folder"
    ON storage.objects
    FOR SELECT
    TO authenticated
    USING (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

DROP POLICY IF EXISTS "Orbito Vault upload own folder" ON storage.objects;
CREATE POLICY "Orbito Vault upload own folder"
    ON storage.objects
    FOR INSERT
    TO authenticated
    WITH CHECK (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

DROP POLICY IF EXISTS "Orbito Vault update own folder" ON storage.objects;
CREATE POLICY "Orbito Vault update own folder"
    ON storage.objects
    FOR UPDATE
    TO authenticated
    USING (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    )
    WITH CHECK (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );

DROP POLICY IF EXISTS "Orbito Vault delete own folder" ON storage.objects;
CREATE POLICY "Orbito Vault delete own folder"
    ON storage.objects
    FOR DELETE
    TO authenticated
    USING (
        bucket_id = 'orbito-vault'
        AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
    );
