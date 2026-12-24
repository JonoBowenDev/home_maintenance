-- Home Maintenance: priorities, kinds of work, seasonal jobs, appliances,
-- tradespeople, costs, calendar feed and weekly email.
--
-- Run once in the Supabase dashboard (SQL Editor -> New query -> paste ->
-- Run), after the first two migration files. Safe to run again.
--
-- Nothing here removes or rewrites existing data. Existing jobs become
-- "Normal" priority "Maintenance" jobs.

-- ---------------------------------------------------------------------------
-- Jobs: priority, kind of work, seasonal timing, linked appliance
-- ---------------------------------------------------------------------------

-- How soon it matters: 'urgent', 'soon' or 'normal'.
alter table public.jobs
  add column if not exists priority text not null default 'normal';
-- Maintenance (keeps things working), repair (something is broken) or
-- project (an improvement).
alter table public.jobs
  add column if not exists work_type text not null default 'maintenance';
-- For 'seasonal' jobs: the months it is due in, 1 to 12 (e.g. {4,10}).
alter table public.jobs
  add column if not exists season_months smallint[];

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'jobs_priority_check') then
    alter table public.jobs add constraint jobs_priority_check
      check (priority in ('urgent', 'soon', 'normal'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'jobs_work_type_check') then
    alter table public.jobs add constraint jobs_work_type_check
      check (work_type in ('maintenance', 'repair', 'project'));
  end if;
end;
$$;

-- Allow the new 'seasonal' kind: due on the 1st of each listed month.
alter table public.jobs drop constraint if exists jobs_kind_check;
alter table public.jobs drop constraint if exists jobs_kind_fields;
alter table public.jobs drop constraint if exists jobs_only_one_offs_finish;
alter table public.jobs add constraint jobs_kind_check
  check (kind in ('repeating', 'dated', 'someday', 'seasonal'));
alter table public.jobs add constraint jobs_kind_fields check (
  (kind = 'repeating' and repeat_every is not null and repeat_unit is not null
     and due_date is not null and season_months is null)
  or (kind = 'dated' and repeat_every is null and repeat_unit is null
     and due_date is not null and season_months is null)
  or (kind = 'someday' and repeat_every is null and repeat_unit is null
     and due_date is null and season_months is null)
  or (kind = 'seasonal' and repeat_every is null and repeat_unit is null
     and due_date is not null and cardinality(season_months) between 1 and 12
     and season_months <@ array[1,2,3,4,5,6,7,8,9,10,11,12]::smallint[])
);
alter table public.jobs add constraint jobs_only_one_offs_finish
  check (finished_on is null or kind in ('dated', 'someday'));

-- ---------------------------------------------------------------------------
-- Appliances: make, model, serial, warranty, manuals
-- ---------------------------------------------------------------------------
create table if not exists public.assets (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 120),
  category_id uuid references public.categories (id) on delete set null,
  make text not null default '',
  model text not null default '',
  serial_number text not null default '',
  purchased_on date,
  warranty_until date,
  notes text not null default '',
  -- The warranty end date the last warning email covered.
  warranty_reminded_for date,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists assets_owner_idx on public.assets (owner_id);

drop trigger if exists assets_set_updated_at on public.assets;
create trigger assets_set_updated_at
  before update on public.assets
  for each row execute function public.set_updated_at();

alter table public.jobs
  add column if not exists asset_id uuid references public.assets (id) on delete set null;

-- ---------------------------------------------------------------------------
-- Tradespeople
-- ---------------------------------------------------------------------------
create table if not exists public.contacts (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 120),
  trade text not null default '',
  phone text not null default '',
  email text not null default '',
  notes text not null default '',
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists contacts_owner_idx on public.contacts (owner_id);

drop trigger if exists contacts_set_updated_at on public.contacts;
create trigger contacts_set_updated_at
  before update on public.contacts
  for each row execute function public.set_updated_at();

-- Who did it and what it cost, on each completion.
alter table public.completions
  add column if not exists contact_id uuid references public.contacts (id) on delete set null;
alter table public.completions
  add column if not exists cost numeric(12, 2) check (cost is null or cost >= 0);

-- ---------------------------------------------------------------------------
-- Attachments can belong to an appliance (manuals, receipts) instead of a job
-- ---------------------------------------------------------------------------
alter table public.attachments
  add column if not exists asset_id uuid references public.assets (id) on delete restrict;
alter table public.attachments alter column job_id drop not null;
alter table public.attachments drop constraint if exists attachments_job_or_asset;
alter table public.attachments add constraint attachments_job_or_asset
  check ((job_id is not null) <> (asset_id is not null));

drop policy if exists "Owner adds attachments" on public.attachments;
create policy "Owner adds attachments" on public.attachments
  for insert to authenticated with check (
    owner_id = (select auth.uid())
    and (attachments.job_id is null or exists (
      select 1 from public.jobs j
      where j.id = attachments.job_id and j.owner_id = (select auth.uid())))
    and (attachments.asset_id is null or exists (
      select 1 from public.assets a
      where a.id = attachments.asset_id and a.owner_id = (select auth.uid())))
    and (attachments.completion_id is null or exists (
      select 1 from public.completions c
      where c.id = attachments.completion_id and c.job_id = attachments.job_id
        and c.owner_id = (select auth.uid())))
    and split_part(storage_path, '/', 1) = (select auth.uid())::text
  );

-- ---------------------------------------------------------------------------
-- Per-person settings kept on the server: the weekly email and the private
-- calendar feed link.
-- ---------------------------------------------------------------------------
create table if not exists public.user_settings (
  owner_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  weekly_email boolean not null default false,
  -- The secret in the calendar feed link. Making a new link changes it.
  calendar_token uuid not null default gen_random_uuid() unique,
  -- The Sunday the last weekly email was sent for, so a rerun sends nothing.
  weekly_sent_for date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists user_settings_set_updated_at on public.user_settings;
create trigger user_settings_set_updated_at
  before update on public.user_settings
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Access rules. Appliances and tradespeople are archived, never deleted,
-- because completions and jobs point at them.
-- ---------------------------------------------------------------------------
revoke all on public.assets, public.contacts, public.user_settings from anon;
grant select, insert, update on public.assets, public.contacts, public.user_settings to authenticated;
revoke delete, truncate on public.assets, public.contacts, public.user_settings from authenticated;

alter table public.assets enable row level security;
alter table public.contacts enable row level security;
alter table public.user_settings enable row level security;

drop policy if exists "Owner reads assets" on public.assets;
create policy "Owner reads assets" on public.assets
  for select to authenticated using (owner_id = (select auth.uid()));
drop policy if exists "Owner adds assets" on public.assets;
create policy "Owner adds assets" on public.assets
  for insert to authenticated with check (
    owner_id = (select auth.uid())
    and (assets.category_id is null or exists (
      select 1 from public.categories c
      where c.id = assets.category_id and c.owner_id = (select auth.uid())))
  );
drop policy if exists "Owner changes assets" on public.assets;
create policy "Owner changes assets" on public.assets
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (
    owner_id = (select auth.uid())
    and (assets.category_id is null or exists (
      select 1 from public.categories c
      where c.id = assets.category_id and c.owner_id = (select auth.uid())))
  );

drop policy if exists "Owner reads contacts" on public.contacts;
create policy "Owner reads contacts" on public.contacts
  for select to authenticated using (owner_id = (select auth.uid()));
drop policy if exists "Owner adds contacts" on public.contacts;
create policy "Owner adds contacts" on public.contacts
  for insert to authenticated with check (owner_id = (select auth.uid()));
drop policy if exists "Owner changes contacts" on public.contacts;
create policy "Owner changes contacts" on public.contacts
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop policy if exists "Owner reads settings" on public.user_settings;
create policy "Owner reads settings" on public.user_settings
  for select to authenticated using (owner_id = (select auth.uid()));
drop policy if exists "Owner adds settings" on public.user_settings;
create policy "Owner adds settings" on public.user_settings
  for insert to authenticated with check (owner_id = (select auth.uid()));
drop policy if exists "Owner changes settings" on public.user_settings;
create policy "Owner changes settings" on public.user_settings
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

-- Jobs may only link to the owner's own appliance.
drop policy if exists "Owner adds jobs" on public.jobs;
create policy "Owner adds jobs" on public.jobs
  for insert to authenticated with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.categories c
                where c.id = jobs.category_id and c.owner_id = (select auth.uid()))
    and (jobs.asset_id is null or exists (
      select 1 from public.assets a
      where a.id = jobs.asset_id and a.owner_id = (select auth.uid())))
  );
drop policy if exists "Owner changes jobs" on public.jobs;
create policy "Owner changes jobs" on public.jobs
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (
    owner_id = (select auth.uid())
    and exists (select 1 from public.categories c
                where c.id = jobs.category_id and c.owner_id = (select auth.uid()))
    and (jobs.asset_id is null or exists (
      select 1 from public.assets a
      where a.id = jobs.asset_id and a.owner_id = (select auth.uid())))
  );

-- ---------------------------------------------------------------------------
-- complete_job, now with who did it and what it cost. Seasonal jobs are
-- rescheduled like repeating ones.
-- ---------------------------------------------------------------------------
drop function if exists public.complete_job(uuid, date, text, date);
create or replace function public.complete_job(
  p_job_id uuid,
  p_done_on date,
  p_notes text default '',
  p_next_due date default null,
  p_contact_id uuid default null,
  p_cost numeric default null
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

  insert into public.completions (job_id, done_on, notes, contact_id, cost)
  values (p_job_id, p_done_on, coalesce(p_notes, ''), p_contact_id, p_cost)
  returning id into v_completion_id;

  if v_kind in ('repeating', 'seasonal') then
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

revoke execute on function public.complete_job(uuid, date, text, date, uuid, numeric) from public, anon;
grant execute on function public.complete_job(uuid, date, text, date, uuid, numeric) to authenticated;

-- ---------------------------------------------------------------------------
-- New accounts also get a "Systems & appliances" category.
-- ---------------------------------------------------------------------------
create or replace function public.create_default_categories()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.categories (owner_id, name, icon)
  values
    (new.id, 'Exterior', 'exterior'),
    (new.id, 'Interior', 'interior'),
    (new.id, 'Garden', 'garden'),
    (new.id, 'Systems & appliances', 'systems'),
    (new.id, 'Renovation', 'renovation')
  on conflict do nothing;
  insert into public.user_settings (owner_id) values (new.id)
  on conflict do nothing;
  return new;
end;
$$;

revoke execute on function public.create_default_categories()
  from public, anon, authenticated;
