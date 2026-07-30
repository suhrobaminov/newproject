-- ============================================================================
-- UniCompass — full schema for a fresh Supabase project (yegjrjbeaomqnmdyvdcx)
-- ============================================================================
-- This is the concatenation of the three migration files already in
-- supabase/migrations/, in order, run as a single script. It recreates every
-- table, index, foreign key, RLS policy, and trigger the app expects.
--
-- HOW TO RUN:
--   Option A (recommended): supabase link --project-ref yegjrjbeaomqnmdyvdcx
--                            supabase db push
--     This applies the 3 migration files individually and keeps your
--     migration history in sync for future changes.
--   Option B: paste this whole file into the Supabase Dashboard → SQL Editor
--     → New query → Run, once, against a brand-new/empty project.
-- ============================================================================


-- Profiles: one per user, stores demographic + academic core
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT,
  region TEXT,
  intended_majors TEXT,
  graduation_year INTEGER,
  gpa_unweighted NUMERIC(3,2),
  gpa_weighted NUMERIC(3,2),
  class_rank TEXT,
  sat_score INTEGER,
  act_score INTEGER,
  ap_count INTEGER DEFAULT 0,
  ib_count INTEGER DEFAULT 0,
  honors_count INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own profile" ON public.profiles FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE TABLE public.extracurriculars (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  category TEXT,
  leadership_role TEXT,
  hours_per_week NUMERIC(5,2),
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.extracurriculars TO authenticated;
GRANT ALL ON public.extracurriculars TO service_role;
ALTER TABLE public.extracurriculars ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own ecs" ON public.extracurriculars FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE TABLE public.awards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  selection_level TEXT,
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.awards TO authenticated;
GRANT ALL ON public.awards TO service_role;
ALTER TABLE public.awards ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own awards" ON public.awards FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE TABLE public.reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  payload JSONB NOT NULL,
  completed_steps JSONB DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.reports TO authenticated;
GRANT ALL ON public.reports TO service_role;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
CREATE POLICY "own reports" ON public.reports FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- updated_at trigger for profiles
CREATE OR REPLACE FUNCTION public.touch_updated_at() RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$ LANGUAGE plpgsql SET search_path = public;
CREATE TRIGGER profiles_touch BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

CREATE TABLE public.comments (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name text NOT NULL,
  rating smallint NOT NULL,
  body text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT ON public.comments TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.comments TO authenticated;
GRANT ALL ON public.comments TO service_role;

ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;

CREATE POLICY "comments readable by all" ON public.comments
  FOR SELECT USING (true);

CREATE POLICY "authed users insert own comment" ON public.comments
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

CREATE POLICY "authors update own comment" ON public.comments
  FOR UPDATE TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY "authors delete own comment" ON public.comments
  FOR DELETE TO authenticated USING (auth.uid() = user_id);

CREATE OR REPLACE FUNCTION public.validate_comment()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF NEW.rating < 1 OR NEW.rating > 5 THEN
    RAISE EXCEPTION 'rating must be between 1 and 5';
  END IF;
  IF length(NEW.body) < 3 OR length(NEW.body) > 1000 THEN
    RAISE EXCEPTION 'body must be 3-1000 chars';
  END IF;
  IF length(NEW.display_name) < 1 OR length(NEW.display_name) > 80 THEN
    RAISE EXCEPTION 'display_name must be 1-80 chars';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER validate_comment_trg BEFORE INSERT OR UPDATE ON public.comments
  FOR EACH ROW EXECUTE FUNCTION public.validate_comment();

ALTER PUBLICATION supabase_realtime ADD TABLE public.comments;
CREATE TABLE public.major_assessments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  answers jsonb NOT NULL DEFAULT '{}'::jsonb,
  trait_scores jsonb,
  results jsonb,
  status text NOT NULL DEFAULT 'in_progress',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.major_assessments TO authenticated;
GRANT ALL ON public.major_assessments TO service_role;

ALTER TABLE public.major_assessments ENABLE ROW LEVEL SECURITY;

CREATE POLICY "own major_assessments" ON public.major_assessments FOR ALL
  USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE TRIGGER touch_major_assessments_updated_at
  BEFORE UPDATE ON public.major_assessments
  FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

CREATE INDEX major_assessments_user_created_idx ON public.major_assessments(user_id, created_at DESC);