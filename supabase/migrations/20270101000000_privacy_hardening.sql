-- Home Maintenance: privacy hardening.
--
-- Run once in the Supabase dashboard (SQL Editor -> New query -> paste ->
-- Run), after the earlier migration files. Safe to run again.
--
-- Nothing here removes or rewrites existing data.
--
-- 1. New tables start closed: nobody can reach one until it is granted.
-- 2. Each role gets only the access it uses, and nothing more.
-- 3. A completion can only point at the owner's own job and tradesperson.
-- 4. The calendar feed is off until the owner turns it on.
-- 5. The attachments bucket is private, even if it was switched by mistake.

-- ---------------------------------------------------------------------------
-- 1. New tables start closed. Supabase projects made before late 2026 gave
--    the app's roles full access to every new table, so one forgotten "enable
--    row level security" would have published it.
-- ---------------------------------------------------------------------------
alter default privileges in schema public
  revoke all on tables from anon, authenticated, service_role;
alter default privileges in schema public
  revoke all on sequences from anon, authenticated, service_role;
alter default privileges in schema public
  revoke all on functions from anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. Least access. Row level security still limits signed-in users to their
--    own rows; these grants limit what they can do with those rows.
-- ---------------------------------------------------------------------------
revoke all on
  public.categories, public.jobs, public.completions, public.attachments,
  public.assets, public.contacts, public.user_settings
from public, anon, authenticated, service_role;

grant select, insert, update, delete on public.categories to authenticated;
grant select, insert, update on
  public.jobs, public.completions, public.assets, public.contacts,
  public.user_settings
to authenticated;
-- An attachment's row never changes once it is added.
grant select, insert on public.attachments to authenticated;

-- The Edge Functions (send-reminders, calendar-feed) use the service role,
-- which ignores row level security. They read only these tables, and change
-- only the columns that record what was emailed. Newer projects give this
-- role no access by default, so the functions need these grants to work.
grant select on
  public.categories, public.jobs, public.assets, public.user_settings
to service_role;
grant update (last_reminded_for) on public.jobs to service_role;
grant update (warranty_reminded_for) on public.assets to service_role;
grant update (weekly_sent_for) on public.user_settings to service_role;

-- Only triggers use this function.
revoke execute on function public.set_updated_at()
  from public, anon, authenticated, service_role;
revoke execute on function public.create_default_categories()
  from public, anon, authenticated, service_role;
revoke execute on function public.complete_job(uuid, date, text, date, uuid, numeric)
  from public, anon, service_role;

-- ---------------------------------------------------------------------------
-- 3. Completions: also check the linked job and tradesperson, on updates as
--    well as inserts.
-- ---------------------------------------------------------------------------
drop policy if exists "Owner adds completions" on public.completions;
create policy "Owner adds completions" on public.completions
  for insert to authenticated with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.jobs j
                where j.id = completions.job_id and j.owner_id = (select auth.uid()))
    and (completions.contact_id is null or exists (
      select 1 from public.contacts c
      where c.id = completions.contact_id and c.owner_id = (select auth.uid())))
  );
drop policy if exists "Owner edits completions" on public.completions;
create policy "Owner edits completions" on public.completions
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.jobs j
                where j.id = completions.job_id and j.owner_id = (select auth.uid()))
    and (completions.contact_id is null or exists (
      select 1 from public.contacts c
      where c.id = completions.contact_id and c.owner_id = (select auth.uid())))
  );

-- ---------------------------------------------------------------------------
-- 4. No calendar link exists until the owner turns the feed on in Settings.
--    Null means off. A link that already exists keeps working until it is
--    turned off there.
-- ---------------------------------------------------------------------------
alter table public.user_settings alter column calendar_token drop default;
alter table public.user_settings alter column calendar_token drop not null;

-- ---------------------------------------------------------------------------
-- 5. Files are only ever readable through a signed-in owner.
-- ---------------------------------------------------------------------------
update storage.buckets set public = false where id = 'attachments' and public;
