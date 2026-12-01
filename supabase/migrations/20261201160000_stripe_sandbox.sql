create table atc_private.stripe_sandbox_providers (
  provider_id uuid primary key references auth.users on delete cascade,
  stripe_account text not null unique check (stripe_account ~ '^acct_[a-zA-Z0-9]+$')
);
create table public.atc_stripe_sandbox_payments (
  quote_id uuid primary key references public.atc_conversation_quotes on delete cascade,
  attempt_id uuid not null unique default gen_random_uuid(),
  customer_id uuid not null references auth.users on delete cascade,
  provider_id uuid not null references auth.users on delete cascade,
  stripe_account text not null,
  labour_cents bigint not null check (labour_cents >= 0),
  materials_cents bigint not null check (materials_cents >= 0),
  commission_cents bigint generated always as ((labour_cents * 200 + 5000) / 10000) stored,
  total_cents bigint generated always as (labour_cents + materials_cents) stored,
  checkout_session text unique,
  payment_intent text unique,
  created_at timestamptz not null default now(),
  paid_at timestamptz,
  check (paid_at is null or (checkout_session is not null and payment_intent is not null))
);
alter table public.atc_stripe_sandbox_payments enable row level security;
revoke all on public.atc_stripe_sandbox_payments from public, anon, authenticated;
grant select(quote_id,labour_cents,materials_cents,commission_cents,total_cents,paid_at)
  on public.atc_stripe_sandbox_payments to authenticated;
grant select,update on public.atc_stripe_sandbox_payments to service_role;
create policy atc_sandbox_payment_participants on public.atc_stripe_sandbox_payments
  for select to authenticated using ((select auth.uid()) in (customer_id,provider_id));

create function atc_private.reserve_stripe_sandbox_payment(p_customer uuid,p_quote uuid)
returns public.atc_stripe_sandbox_payments
language plpgsql security definer set search_path='' as $$
declare result public.atc_stripe_sandbox_payments;
begin
  insert into public.atc_stripe_sandbox_payments
    (quote_id,customer_id,provider_id,stripe_account,labour_cents,materials_cents)
  select q.id,t.customer_id,t.provider_id,p.stripe_account,(q.labour*100)::bigint,(q.materials*100)::bigint
  from public.atc_conversation_quotes q
  join public.atc_threads t on t.id=q.thread_id
  join public.atc_job_completions c on c.quote_id=q.id
  join atc_private.stripe_sandbox_providers p on p.provider_id=t.provider_id
  where q.id=p_quote and t.customer_id=p_customer and q.provider_id=t.provider_id
    and q.status='accepted' and c.completed_at is not null and q.labour+q.materials>=0.50
    and q.labour between 0 and 999999.99 and q.materials between 0 and 999999.99
    and q.labour+q.materials<=999999.99
  on conflict (quote_id) do nothing;

  select * into result from public.atc_stripe_sandbox_payments
    where quote_id=p_quote and customer_id=p_customer;
  if not found then raise exception 'Eligible completed booking required'; end if;
  return result;
end;
$$;
create function public.atc_reserve_stripe_sandbox_payment(p_customer uuid,p_quote uuid)
returns jsonb
language sql set search_path='' as $$
  select to_jsonb(atc_private.reserve_stripe_sandbox_payment(p_customer,p_quote))
$$;

revoke execute on function atc_private.reserve_stripe_sandbox_payment(uuid,uuid),
  public.atc_reserve_stripe_sandbox_payment(uuid,uuid) from public, anon, authenticated;
grant usage on schema atc_private to service_role;
grant execute on function atc_private.reserve_stripe_sandbox_payment(uuid,uuid),
  public.atc_reserve_stripe_sandbox_payment(uuid,uuid) to service_role;
