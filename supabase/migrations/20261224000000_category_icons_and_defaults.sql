-- Home Maintenance: category icons and default categories.
--
-- Run once in the Supabase dashboard (SQL Editor -> New query -> paste ->
-- Run), after 20261223000000_initial_schema.sql. Safe to run again.
--
-- 1. Lets each category keep the icon picked for it.
-- 2. Gives every NEW account four starting categories: Exterior, Interior,
--    Garden and Renovation. They can be renamed or removed like any other.
--    Existing accounts are not changed.

-- 1. The icon picked for a category, as a key from the app's icon list
--    (lib/features/common/category_icons.dart). Null means the app guesses
--    an icon from the name.
alter table public.categories
  add column if not exists icon text
  check (icon is null or icon ~ '^[a-z_]{1,40}$');

-- 2. Default categories for new accounts.
-- Runs as the table owner (security definer) because the new user isn't
-- signed in yet when their account is created, so row level security would
-- otherwise block the insert. It only ever writes rows for that new user.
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
    (new.id, 'Renovation', 'renovation')
  on conflict do nothing;
  return new;
end;
$$;

-- Only the trigger may call it.
revoke execute on function public.create_default_categories()
  from public, anon, authenticated;

drop trigger if exists on_auth_user_created_add_default_categories on auth.users;
create trigger on_auth_user_created_add_default_categories
  after insert on auth.users
  for each row execute function public.create_default_categories();
