-- Home Maintenance: schedule the daily reminder email.
--
-- Run once in the Supabase dashboard (SQL Editor) AFTER the send-reminders
-- Edge Function is deployed. See docs/SETUP.md, step 6.
--
-- Before running, replace the two placeholders:
--   <PROJECT_URL>  your project URL, like https://abcdefghijkl.supabase.co
--   <CRON_SECRET>  the same random string you saved as the function's
--                  CRON_SECRET secret
-- The values are kept in the encrypted Vault, not in this file or the repo.

create extension if not exists pg_cron;
create extension if not exists pg_net;

select vault.create_secret('<PROJECT_URL>', 'project_url');
select vault.create_secret('<CRON_SECRET>', 'reminder_cron_secret');

-- Supabase Cron runs in UTC. 22:00 UTC is 8:00 am in Brisbane the next day
-- (Queensland has no daylight saving).
select cron.schedule(
  'send-daily-reminders',
  '0 22 * * *',
  $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets
            where name = 'project_url') || '/functions/v1/send-reminders',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', (select decrypted_secret from vault.decrypted_secrets
                        where name = 'reminder_cron_secret')
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 30000
  );
  $$
);

-- To check it ran:   select * from cron.job_run_details order by start_time desc limit 5;
-- To stop it:        select cron.unschedule('send-daily-reminders');
