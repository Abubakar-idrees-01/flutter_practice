-- A notification that could not be delivered within an hour is no longer
-- useful (and would arrive as a confusing burst after an outage), so drop it.
select cron.schedule(
  'whenly-outbox-cleanup',
  '*/5 * * * *',
  $$delete from public.notification_outbox
    where created_at < now() - interval '1 hour'$$
);
