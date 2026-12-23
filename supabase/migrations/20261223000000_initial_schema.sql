-- Home Maintenance: initial database schema.
--
-- Run once in the Supabase dashboard: SQL Editor -> New query -> paste -> Run.
-- See docs/SETUP.md.
--
-- Rules this schema enforces:
-- * Every row belongs to one signed-in user (owner_id) and row level security
--   means only that user can see or change it.
-- * History is kept for good: there is no delete policy on jobs, completions
--   or attachments, so the app cannot remove them. Jobs are archived instead.
-- * A category can only be deleted when no job (archived ones included)
--   refers to it.

-- Keeps updated_at current on every update.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Categories
-- ---------------------------------------------------------------------------
create table public.categories (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 80),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index categories_owner_name_key
  on public.categories (owner_id, lower(btrim(name)));

create trigger categories_set_updated_at
  before update on public.categories
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Jobs
-- ---------------------------------------------------------------------------
create table public.jobs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  category_id uuid not null references public.categories (id) on delete restrict,
  name text not null check (length(btrim(name)) between 1 and 200),
  notes text not null default '',
  -- 'repeating', 'dated' (one-off with a date) or 'someday' (one-off, no date)
  kind text not null check (kind in ('repeating', 'dated', 'someday')),
  repeat_every integer check (repeat_every between 1 and 1000),
  repeat_unit text check (repeat_unit in ('day', 'week', 'month', 'year')),
  -- The date the job is next due. Null for 'someday' jobs.
  due_date date,
  -- Set when a one-off job is done; it then leaves the to-do lists.
  finished_on date,
  -- The due date the last reminder email covered. Stops repeat emails.
  last_reminded_for date,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint jobs_kind_fields check (
    (kind = 'repeating' and repeat_every is not null and repeat_unit is not null and due_date is not null)
    or (kind = 'dated' and repeat_every is null and repeat_unit is null and due_date is not null)
    or (kind = 'someday' and repeat_every is null and repeat_unit is null and due_date is null)
  ),
  constraint jobs_only_one_offs_finish check (finished_on is null or kind <> 'repeating')
);

create index jobs_owner_idx on public.jobs (owner_id);
create index jobs_category_idx on public.jobs (category_id);
create index jobs_due_idx on public.jobs (due_date)
  where archived_at is null and finished_on is null;

create trigger jobs_set_updated_at
  before update on public.jobs
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Completions: every time a job was done. Kept for good.
-- ---------------------------------------------------------------------------
create table public.completions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  job_id uuid not null references public.jobs (id) on delete restrict,
  done_on date not null,
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index completions_owner_idx on public.completions (owner_id);
create index completions_job_idx on public.completions (job_id);

create trigger completions_set_updated_at
  before update on public.completions
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Attachments: photos and files. The file itself is in the private
-- 'attachments' storage bucket; this table stores its path.
-- ---------------------------------------------------------------------------
create table public.attachments (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  job_id uuid not null references public.jobs (id) on delete restrict,
  -- Null for a photo or file added while the job was still to do.
  completion_id uuid references public.completions (id) on delete restrict,
  storage_path text not null unique,
  file_name text not null,
  content_type text,
  size_bytes bigint,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index attachments_owner_idx on public.attachments (owner_id);
create index attachments_job_idx on public.attachments (job_id);

create trigger attachments_set_updated_at
  before update on public.attachments
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Row level security: only the owner can read or change their rows.
-- Inserts and updates also check that linked rows belong to the same owner.
-- ---------------------------------------------------------------------------
-- Signed-in users may use these tables (row level security below limits them
-- to their own rows). Signed-out visitors get nothing. Note there is no
-- delete permission except on categories.
revoke all on public.categories, public.jobs, public.completions, public.attachments from anon;
grant select, insert, update, delete on public.categories to authenticated;
grant select, insert, update on public.jobs, public.completions, public.attachments to authenticated;
revoke delete, truncate on public.jobs, public.completions, public.attachments from authenticated;

alter table public.categories enable row level security;
alter table public.jobs enable row level security;
alter table public.completions enable row level security;
alter table public.attachments enable row level security;

create policy "Owner reads categories" on public.categories
  for select to authenticated using (owner_id = (select auth.uid()));
create policy "Owner adds categories" on public.categories
  for insert to authenticated with check (owner_id = (select auth.uid()));
create policy "Owner renames categories" on public.categories
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));
create policy "Owner deletes empty categories" on public.categories
  for delete to authenticated using (owner_id = (select auth.uid()));

create policy "Owner reads jobs" on public.jobs
  for select to authenticated using (owner_id = (select auth.uid()));
create policy "Owner adds jobs" on public.jobs
  for insert to authenticated with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.categories c
                where c.id = category_id and c.owner_id = (select auth.uid()))
  );
create policy "Owner changes jobs" on public.jobs
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.categories c
                where c.id = category_id and c.owner_id = (select auth.uid()))
  );

create policy "Owner reads completions" on public.completions
  for select to authenticated using (owner_id = (select auth.uid()));
create policy "Owner adds completions" on public.completions
  for insert to authenticated with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.jobs j
                where j.id = job_id and j.owner_id = (select auth.uid()))
  );
create policy "Owner edits completions" on public.completions
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "Owner reads attachments" on public.attachments
  for select to authenticated using (owner_id = (select auth.uid()));
create policy "Owner adds attachments" on public.attachments
  for insert to authenticated with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.jobs j
                where j.id = job_id and j.owner_id = (select auth.uid()))
    and (completion_id is null or exists (
      select 1 from public.completions c
      where c.id = attachments.completion_id and c.job_id = attachments.job_id
        and c.owner_id = (select auth.uid())))
    and split_part(storage_path, '/', 1) = (select auth.uid())::text
  );

-- ---------------------------------------------------------------------------
-- complete_job: records a completion and updates the job in one step, so
-- the two can never get out of step. The app works out the next due date
-- (lib/domain/due_rules.dart) and passes it in for repeating jobs.
-- Runs with the caller's permissions, so row level security still applies.
-- ---------------------------------------------------------------------------
create or replace function public.complete_job(
  p_job_id uuid,
  p_done_on date,
  p_notes text default '',
  p_next_due date default null
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_kind text;
  v_completion_id uuid;
begin
  select kind into v_kind
  from public.jobs
  where id = p_job_id and archived_at is null and finished_on is null
  for update;

  if v_kind is null then
    raise exception 'Job not found, archived or already finished';
  end if;

  insert into public.completions (job_id, done_on, notes)
  values (p_job_id, p_done_on, coalesce(p_notes, ''))
  returning id into v_completion_id;

  if v_kind = 'repeating' then
    if p_next_due is null then
      raise exception 'A repeating job needs its next due date';
    end if;
    update public.jobs
    set due_date = p_next_due, last_reminded_for = null
    where id = p_job_id;
  else
    update public.jobs
    set finished_on = p_done_on
    where id = p_job_id;
  end if;

  return v_completion_id;
end;
$$;

revoke execute on function public.complete_job(uuid, date, text, date) from public, anon;
grant execute on function public.complete_job(uuid, date, text, date) to authenticated;

-- ---------------------------------------------------------------------------
-- Storage: a private bucket. Files live under '<user id>/<job id>/...', and
-- only the owner of that folder can read or add files. No delete policy.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit)
values ('attachments', 'attachments', false, 20971520) -- 20 MB per file
on conflict (id) do nothing;

create policy "Owner reads own files" on storage.objects
  for select to authenticated
  using (bucket_id = 'attachments'
         and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Owner adds own files" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'attachments'
              and (storage.foldername(name))[1] = (select auth.uid())::text);
