alter table public.atc_jobs
  add column expiry_days integer not null default 30 check (expiry_days in (7, 14, 30, 60)),
  add column expires_at timestamptz;

update public.atc_jobs set expires_at = created_at + interval '30 days';
alter table public.atc_jobs alter column expires_at set not null;
alter table public.atc_jobs drop constraint atc_jobs_status_check;
alter table public.atc_jobs add constraint atc_jobs_status_check
  check (status in ('open', 'booked', 'completed', 'cancelled', 'expired'));
create index atc_jobs_expiry on public.atc_jobs (expires_at) where status = 'open';

alter table public.atc_job_notifications alter column quote_id drop not null;
alter table public.atc_job_notifications drop constraint atc_job_notifications_kind_check;
alter table public.atc_job_notifications add constraint atc_job_notifications_kind_check
  check (kind in ('pending_daily', 'job_24h', 'expiry_warning', 'expired', 'message', 'quote_received', 'quote_decided', 'verification'));
alter table public.atc_job_notifications add column job_id uuid references public.atc_jobs on delete cascade;
create unique index atc_expiry_notice_once on public.atc_job_notifications
  (recipient_id, job_id, kind, reminder_key) where job_id is not null;
create index atc_notifications_recent on public.atc_job_notifications (recipient_id, created_at desc);

create or replace function atc_private.set_job_expiry() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.created_at := statement_timestamp();
    new.expires_at := new.created_at + new.expiry_days * interval '1 day';
  elsif old.status = 'open' and new.status = 'booked' and old.expires_at <= clock_timestamp() then
    raise exception 'This job has expired';
  end if;
  return new;
end;
$$;
create trigger atc_set_job_expiry before insert or update of status on public.atc_jobs
  for each row execute function atc_private.set_job_expiry();

alter policy atc_jobs_read on public.atc_jobs using (
  customer_id = (select auth.uid()) or
  ((select auth.uid()) is not null and status = 'open' and expires_at > statement_timestamp()) or
  exists (select 1 from public.atc_threads t where t.job_id = atc_jobs.id and t.provider_id = (select auth.uid()))
);

alter policy atc_v17_request_read on public.atc_reschedule_requests using (
  exists (select 1 from public.atc_job_schedules s
    where s.quote_id = atc_reschedule_requests.quote_id
      and (select auth.uid()) in (s.customer_id, s.provider_id))
);

create function atc_private.require_open_quote_job() returns trigger
language plpgsql security definer set search_path = '' as $$
declare job uuid;
begin
  if tg_table_name = 'atc_conversation_quotes' then
    select job_id into job from public.atc_threads where id = new.thread_id;
  else
    job := new.job_id;
  end if;
  perform 1 from public.atc_jobs where id = job and status = 'open'
    and expires_at > clock_timestamp() for update;
  if not found then raise exception 'This job is no longer open for quotes'; end if;
  return new;
end;
$$;
create trigger atc_require_open_job before insert on public.atc_conversation_quotes
  for each row execute function atc_private.require_open_quote_job();
create trigger atc_require_open_job before insert on public.atc_quotes
  for each row execute function atc_private.require_open_quote_job();
create trigger atc_require_open_job before insert on public.atc_threads
  for each row execute function atc_private.require_open_quote_job();

create function atc_private.expire_jobs() returns void
language plpgsql set search_path = '' as $$
begin
  insert into public.atc_job_notifications(recipient_id,job_id,kind,reminder_key,title,body)
  select customer_id,id,'expiry_warning',extract(epoch from expires_at)::text,
    'Your job expires soon','Open My jobs to renew "' || title || '".'
  from public.atc_jobs where status = 'open' and expires_at > now() and expires_at <= now() + interval '3 days'
  on conflict do nothing;

  with expired as (
    update public.atc_jobs set status = 'expired'
    where status = 'open' and expires_at <= now()
    returning id, customer_id, title, expires_at
  ), old_quotes as (
    update public.atc_conversation_quotes q set status = 'declined', decided_at = now()
    from public.atc_threads t, expired e
    where t.job_id = e.id and q.thread_id = t.id and q.status = 'pending'
  ), legacy_quotes as (
    update public.atc_quotes q set status = 'declined'
    from expired e where q.job_id = e.id and q.status = 'pending'
  )
  insert into public.atc_job_notifications(recipient_id,job_id,kind,reminder_key,title,body)
  select customer_id,id,'expired',extract(epoch from expires_at)::text,
    'Your job expired','Open My jobs to renew "' || title || '".' from expired
  on conflict do nothing;
end;
$$;

create function atc_private.renew_job(p_job uuid) returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare
  previous public.atc_jobs%rowtype;
  new_expiry timestamptz;
begin
  select * into previous from public.atc_jobs
  where id = p_job and customer_id = auth.uid()
    and (status = 'expired' or (status = 'open' and expires_at <= now() + interval '3 days'))
  for update;
  if not found then raise exception 'Only your expired jobs or jobs expiring within three days can be renewed'; end if;
  if previous.status = 'open' and previous.expires_at <= clock_timestamp() then
    update public.atc_conversation_quotes q set status = 'declined', decided_at = now()
    from public.atc_threads t where q.thread_id = t.id and t.job_id = p_job and q.status = 'pending';
    update public.atc_quotes set status = 'declined' where job_id = p_job and status = 'pending';
  end if;
  update public.atc_jobs set status = 'open', expires_at = clock_timestamp() + expiry_days * interval '1 day'
    where id = p_job returning expires_at into new_expiry;
  return new_expiry;
end;
$$;
create function public.atc_renew_job(p_job uuid) returns timestamptz
language sql set search_path = '' as $$ select atc_private.renew_job(p_job) $$;

create function atc_private.notify_marketplace_activity() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  parties public.atc_threads%rowtype;
  recipient uuid;
  notice_kind text;
  notice_title text;
  notice_body text;
  quote uuid;
begin
  select * into strict parties from public.atc_threads where id = new.thread_id;
  if tg_table_name = 'atc_messages' then
    recipient := case when new.sender_id = parties.customer_id then parties.provider_id else parties.customer_id end;
    notice_kind := 'message';
    notice_title := 'New message';
    notice_body := 'Open Messages & quotes to reply.';
  elsif tg_op = 'INSERT' then
    recipient := parties.customer_id;
    quote := new.id;
    notice_kind := 'quote_received';
    notice_title := 'New quote';
    notice_body := 'Open Messages & quotes to review it.';
  elsif old.status is distinct from new.status then
    recipient := parties.provider_id;
    quote := new.id;
    notice_kind := 'quote_decided';
    notice_title := case when new.status = 'accepted' then 'Quote accepted' else 'Quote closed' end;
    notice_body := 'Open Messages & quotes for the latest status.';
  else
    return new;
  end if;
  insert into public.atc_job_notifications (recipient_id, quote_id, job_id, kind, reminder_key, title, body)
  values (recipient, quote, parties.job_id, notice_kind, new.id::text, notice_title, notice_body)
  on conflict do nothing;
  return new;
end;
$$;
create trigger atc_notify_message after insert on public.atc_messages
  for each row execute function atc_private.notify_marketplace_activity();
create trigger atc_notify_quote after insert or update of status on public.atc_conversation_quotes
  for each row execute function atc_private.notify_marketplace_activity();

revoke execute on function atc_private.set_job_expiry(), atc_private.require_open_quote_job(),
  atc_private.expire_jobs(), atc_private.notify_marketplace_activity() from public, anon, authenticated;
revoke execute on function atc_private.renew_job(uuid), public.atc_renew_job(uuid) from public, anon;
grant usage on schema atc_private to authenticated;
grant execute on function atc_private.renew_job(uuid), public.atc_renew_job(uuid) to authenticated;
revoke execute on function public.atc_generate_job_reminders() from public, anon, authenticated;
select cron.schedule('atc-expire-open-jobs', '*/5 * * * *', 'select atc_private.expire_jobs()');
