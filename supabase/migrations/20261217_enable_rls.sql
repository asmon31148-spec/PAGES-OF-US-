-- ============================================================================
-- Production Row Level Security (RLS) Migration for Pages of Us
-- ============================================================================

BEGIN;

ALTER TABLE public.memories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.letters ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.milestones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.spaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_content ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 1. public.spaces
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "spaces_member_select" ON public.spaces;
DROP POLICY IF EXISTS "spaces_member_upsert" ON public.spaces;

CREATE POLICY "spaces_member_select" ON public.spaces
  FOR SELECT
  USING (
    creator_id = (auth.jwt()->>'sub')
    OR partner_id = (auth.jwt()->>'sub')
  );

CREATE POLICY "spaces_member_upsert" ON public.spaces
  FOR ALL
  USING (
    creator_id = (auth.jwt()->>'sub')
    OR partner_id = (auth.jwt()->>'sub')
  )
  WITH CHECK (
    creator_id = (auth.jwt()->>'sub')
    OR partner_id = (auth.jwt()->>'sub')
  );

-- ----------------------------------------------------------------------------
-- 2. public.memories
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Allow all memories" ON public.memories;
DROP POLICY IF EXISTS "Allow authenticated memories access" ON public.memories;
DROP POLICY IF EXISTS "memories_couple_read" ON public.memories;
DROP POLICY IF EXISTS "memories_owner_insert" ON public.memories;
DROP POLICY IF EXISTS "memories_owner_update" ON public.memories;
DROP POLICY IF EXISTS "memories_owner_delete" ON public.memories;

CREATE POLICY "memories_couple_read" ON public.memories
  FOR SELECT
  USING (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
    OR EXISTS (
      SELECT 1 FROM public.spaces s
      WHERE s.id = memories.space_id
        AND (
          s.creator_id = (auth.jwt()->>'sub')
          OR s.partner_id = (auth.jwt()->>'sub')
        )
    )
  );

CREATE POLICY "memories_owner_insert" ON public.memories
  FOR INSERT
  WITH CHECK (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
  );

CREATE POLICY "memories_owner_update" ON public.memories
  FOR UPDATE
  USING (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
    OR EXISTS (
      SELECT 1 FROM public.spaces s
      WHERE s.id = memories.space_id
        AND (s.creator_id = (auth.jwt()->>'sub') OR s.partner_id = (auth.jwt()->>'sub'))
    )
  );

CREATE POLICY "memories_owner_delete" ON public.memories
  FOR DELETE
  USING (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
  );

-- ----------------------------------------------------------------------------
-- 3. public.letters
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "letters_couple_read" ON public.letters;
DROP POLICY IF EXISTS "letters_owner_insert" ON public.letters;
DROP POLICY IF EXISTS "letters_owner_delete" ON public.letters;

CREATE POLICY "letters_couple_read" ON public.letters
  FOR SELECT
  USING (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
    OR EXISTS (
      SELECT 1 FROM public.spaces s
      WHERE s.id = letters.space_id
        AND (
          s.creator_id = (auth.jwt()->>'sub')
          OR s.partner_id = (auth.jwt()->>'sub')
        )
    )
  );

CREATE POLICY "letters_owner_insert" ON public.letters
  FOR INSERT
  WITH CHECK (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
  );

CREATE POLICY "letters_owner_delete" ON public.letters
  FOR DELETE
  USING (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
  );

-- ----------------------------------------------------------------------------
-- 4. public.milestones
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "milestones_couple_read" ON public.milestones;
DROP POLICY IF EXISTS "milestones_owner_insert" ON public.milestones;
DROP POLICY IF EXISTS "milestones_owner_delete" ON public.milestones;

CREATE POLICY "milestones_couple_read" ON public.milestones
  FOR SELECT
  USING (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
    OR EXISTS (
      SELECT 1 FROM public.spaces s
      WHERE s.id = milestones.space_id
        AND (
          s.creator_id = (auth.jwt()->>'sub')
          OR s.partner_id = (auth.jwt()->>'sub')
        )
    )
  );

CREATE POLICY "milestones_owner_insert" ON public.milestones
  FOR INSERT
  WITH CHECK (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
  );

CREATE POLICY "milestones_owner_delete" ON public.milestones
  FOR DELETE
  USING (
    split_part(author, ':::', 2) = (auth.jwt()->>'sub')
    OR author = (auth.jwt()->>'sub')
  );

-- ----------------------------------------------------------------------------
-- 5. public.app_content (space-scoped JSON blobs)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "app_content_space_access" ON public.app_content;

CREATE POLICY "app_content_space_access" ON public.app_content
  FOR ALL
  USING (
    (auth.jwt()->>'sub') IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.spaces s
      WHERE (
        s.creator_id = (auth.jwt()->>'sub')
        OR s.partner_id = (auth.jwt()->>'sub')
      )
      AND app_content.id LIKE '%' || s.id || '%'
    )
  )
  WITH CHECK (
    (auth.jwt()->>'sub') IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.spaces s
      WHERE (
        s.creator_id = (auth.jwt()->>'sub')
        OR s.partner_id = (auth.jwt()->>'sub')
      )
      AND app_content.id LIKE '%' || s.id || '%'
    )
  );

COMMIT;
