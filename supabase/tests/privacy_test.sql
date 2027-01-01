-- Proves that the database keeps each person's data private. Run with
-- supabase/tests/run.sh. Any failure stops with "PRIVACY TEST FAILED".
--
-- Part 1 looks at every table in the public schema, so a table added later
-- is checked without editing this file.

create function pg_temp.check_that(ok boolean, what text) returns void
language plpgsql as $$
begin
  if ok is not true then raise exception 'PRIVACY TEST FAILED: %', what; end if;
end $$;

-- Runs a statement that must be refused or must touch no rows.
create function pg_temp.must_not(statement text, what text) returns void
language plpgsql as $$
declare touched bigint;
begin
  begin
    execute statement;
    get diagnostics touched = row_count;
  exception when insufficient_privilege then
    return; -- Refused by a grant or a row level security rule.
  end;
  if touched > 0 then raise exception 'PRIVACY TEST FAILED: %', what; end if;
end $$;

-- ---------------------------------------------------------------------------
-- 1. Rules for every table and function, present and future
-- ---------------------------------------------------------------------------
do $$
declare t record; f record; r text; p text;
begin
  for t in select c.oid, c.relname, c.relkind, c.relrowsecurity from pg_class c
           where c.relnamespace = 'public'::regnamespace
             and c.relkind in ('r', 'p', 'v', 'm', 'f') loop
    perform pg_temp.check_that(t.relkind in ('r', 'p'),
      t.relname || ' is a view or similar, which can skip row level security; add a check for it');
    perform pg_temp.check_that(t.relrowsecurity,
      'row level security is off on ' || t.relname);
    perform pg_temp.check_that(
      exists (select 1 from information_schema.columns
              where table_schema = 'public' and table_name = t.relname
                and column_name = 'owner_id'),
      t.relname || ' has no owner_id');
    foreach p in array array['select', 'insert', 'update', 'delete', 'truncate', 'references', 'trigger'] loop
      perform pg_temp.check_that(not has_table_privilege('anon', t.oid, p),
        'signed-out visitors can ' || p || ' ' || t.relname);
    end loop;
    perform pg_temp.check_that(not has_any_column_privilege('anon', t.oid, 'select'),
      'signed-out visitors can read columns of ' || t.relname);
    perform pg_temp.check_that(not has_table_privilege('authenticated', t.oid, 'truncate'),
      'the app can empty ' || t.relname);
    perform pg_temp.check_that(
      t.relname = 'categories' or not has_table_privilege('authenticated', t.oid, 'delete'),
      'the app can delete from ' || t.relname);
  end loop;

  -- Every rule must be about the signed-in owner.
  for t in select tablename, policyname, roles, coalesce(qual, with_check) as rule
           from pg_policies where schemaname = 'public' loop
    perform pg_temp.check_that(t.roles = array['authenticated']::name[],
      'policy "' || t.policyname || '" is not limited to signed-in users');
    perform pg_temp.check_that(t.rule ~ 'owner_id = \( SELECT auth\.uid\(\)',
      'policy "' || t.policyname || '" does not check the owner');
  end loop;

  for f in select oid, proname from pg_proc where pronamespace = 'public'::regnamespace loop
    perform pg_temp.check_that(not has_function_privilege('anon', f.oid, 'execute'),
      'signed-out visitors can run ' || f.proname);
  end loop;

  perform pg_temp.check_that(
    (select not public from storage.buckets where id = 'attachments'),
    'the attachments bucket is public');
  -- The reminder functions never need these.
  foreach r in array array['contacts', 'completions', 'attachments'] loop
    perform pg_temp.check_that(
      not has_table_privilege('service_role', 'public.' || r, 'select'),
      'the Edge Functions can read ' || r);
  end loop;
end $$;

-- A table made from now on starts closed.
create table public.future_table (id int);
select pg_temp.check_that(
  not has_table_privilege('anon', 'public.future_table', 'select')
  and not has_table_privilege('authenticated', 'public.future_table', 'select'),
  'a new table is open by default');
drop table public.future_table;

-- ---------------------------------------------------------------------------
-- 2. Two people: A has data, B tries to get at it
-- ---------------------------------------------------------------------------
insert into auth.users values
  ('aaaaaaaa-0000-4000-8000-000000000000', 'a@example.com'),
  ('bbbbbbbb-0000-4000-8000-000000000000', 'b@example.com');

select pg_temp.check_that(
  (select count(*) = 2 and count(calendar_token) = 0 from public.user_settings),
  'a new account already has a calendar link');

set role authenticated;
select set_config('request.jwt.claim.sub', 'aaaaaaaa-0000-4000-8000-000000000000', false);
insert into public.jobs (id, category_id, name, kind)
  select 'aaaaaaaa-0000-4000-8000-000000000001', id, 'A job', 'someday'
  from public.categories where name = 'Interior';
insert into public.contacts (id, name) values ('aaaaaaaa-0000-4000-8000-000000000002', 'A plumber');
insert into public.assets (id, name) values ('aaaaaaaa-0000-4000-8000-000000000003', 'A oven');
insert into public.attachments (job_id, storage_path, file_name) values
  ('aaaaaaaa-0000-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-000000000000/j/photo.jpg', 'photo.jpg');
insert into storage.objects (bucket_id, name) values
  ('attachments', 'aaaaaaaa-0000-4000-8000-000000000000/j/photo.jpg');
-- The normal way to finish a job still works, tradesperson included.
select pg_temp.check_that(
  public.complete_job('aaaaaaaa-0000-4000-8000-000000000001', '2027-01-01', 'Done', null,
    'aaaaaaaa-0000-4000-8000-000000000002', 10) is not null, 'complete_job works');
update public.user_settings set calendar_token = gen_random_uuid();
update public.user_settings set calendar_token = null;

select set_config('request.jwt.claim.sub', 'bbbbbbbb-0000-4000-8000-000000000000', false);
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    perform pg_temp.must_not(format(
      'select 1 from public.%I where owner_id <> %L', t, auth.uid()),
      'B can read A''s ' || t);
    perform pg_temp.must_not(format(
      'update public.%I set owner_id = owner_id where owner_id <> %L', t, auth.uid()),
      'B can change A''s ' || t);
    perform pg_temp.must_not(format(
      'delete from public.%I where owner_id <> %L', t, auth.uid()),
      'B can delete A''s ' || t);
  end loop;
end $$;
select pg_temp.must_not('select 1 from storage.objects', 'B can read A''s files');
select pg_temp.must_not(
  $q$insert into storage.objects (bucket_id, name) values ('attachments', 'aaaaaaaa-0000-4000-8000-000000000000/j/x.jpg')$q$,
  'B can add to A''s files');

-- B may not point their own rows at A's.
insert into public.jobs (id, category_id, name, kind)
  select 'bbbbbbbb-0000-4000-8000-000000000001', id, 'B job', 'someday'
  from public.categories where name = 'Interior';
insert into public.completions (id, job_id, done_on) values
  ('bbbbbbbb-0000-4000-8000-000000000004', 'bbbbbbbb-0000-4000-8000-000000000001', '2027-01-01');
select pg_temp.must_not(
  $q$insert into public.completions (job_id, done_on) values ('aaaaaaaa-0000-4000-8000-000000000001', '2027-01-01')$q$,
  'B can complete A''s job');
select pg_temp.must_not(
  $q$insert into public.completions (job_id, done_on, contact_id) values ('bbbbbbbb-0000-4000-8000-000000000001', '2027-01-01', 'aaaaaaaa-0000-4000-8000-000000000002')$q$,
  'B can link A''s tradesperson');
select pg_temp.must_not(
  $q$update public.completions set job_id = 'aaaaaaaa-0000-4000-8000-000000000001'$q$,
  'B can move a completion to A''s job');
select pg_temp.must_not(
  $q$update public.jobs set asset_id = 'aaaaaaaa-0000-4000-8000-000000000003'$q$,
  'B can link A''s appliance');
select pg_temp.must_not(
  $q$insert into public.contacts (name, owner_id) values ('x', 'aaaaaaaa-0000-4000-8000-000000000000')$q$,
  'B can add rows as A');
reset role;

-- ---------------------------------------------------------------------------
-- 3. Signed-out visitors, and the Edge Functions
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claim.sub', '', false);
set role anon;
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    perform pg_temp.must_not(format('select 1 from public.%I', t),
      'a signed-out visitor can read ' || t);
  end loop;
end $$;
select pg_temp.must_not('select 1 from storage.objects', 'a signed-out visitor can read files');
reset role;

-- What send-reminders and calendar-feed do must still be allowed.
set role service_role;
select pg_temp.check_that((select count(*) = 2 from public.jobs j
  join public.categories c on c.id = j.category_id), 'the functions can read jobs');
update public.jobs set last_reminded_for = '2027-01-01';
update public.assets set warranty_reminded_for = '2027-01-01';
update public.user_settings set weekly_sent_for = '2027-01-01' where weekly_email;
select pg_temp.must_not('update public.jobs set name = name', 'the functions can rewrite jobs');
reset role;

select 'All privacy tests passed' as result;
