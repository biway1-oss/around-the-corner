begin;
alter table public.atc_stripe_sandbox_payments alter column charge_mode set default 'direct';
create function atc_private.eligible_stripe_sandbox_quotes()
returns table(quote_id uuid)
language sql stable security definer set search_path=''
as $$
 select q.id from public.atc_conversation_quotes q
 join public.atc_threads t on t.id=q.thread_id
 join public.atc_job_completions c on c.quote_id=q.id
 join public.atc_job_schedules s on s.quote_id=q.id
 join atc_private.stripe_sandbox_providers p on p.provider_id=t.provider_id
 where t.customer_id=auth.uid() and auth.uid() is not null and q.provider_id=t.provider_id
 and q.status='accepted' and q.currency='CAD' and s.status='completed'
 and c.completed_at is not null and c.provider_confirmed_at is not null and c.customer_confirmed_at is not null
 and q.labour+q.materials between 0.50 and 999999.99 and q.labour between 0 and 999999.99 and q.materials between 0 and 999999.99
 order by q.id
$$;
revoke all on function atc_private.eligible_stripe_sandbox_quotes() from public,anon,authenticated;
grant execute on function atc_private.eligible_stripe_sandbox_quotes() to authenticated;
create function public.atc_eligible_stripe_sandbox_quotes()
returns table(quote_id uuid) language sql stable security invoker set search_path=''
as $$ select * from atc_private.eligible_stripe_sandbox_quotes() $$;
revoke all on function public.atc_eligible_stripe_sandbox_quotes() from public,anon,authenticated;
grant execute on function public.atc_eligible_stripe_sandbox_quotes() to authenticated;
commit;