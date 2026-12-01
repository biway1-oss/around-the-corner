create table atc_private.marketplace_admins (
  user_id uuid primary key references auth.users on delete cascade
);
create table public.atc_provider_verifications (
  provider_id uuid primary key references auth.users on delete cascade,
  business_name text not null check (length(business_name) between 2 and 120),
  service text not null check (length(service) between 2 and 120),
  credential_reference text not null check (length(credential_reference) between 2 and 250),
  status text not null default 'pending' check (status in ('pending','verified','declined')),
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewer_id uuid references auth.users on delete set null
);
create table public.atc_referral_codes (
  owner_id uuid primary key references auth.users on delete cascade,
  code text not null unique default replace(gen_random_uuid()::text, '-', '')
);
create table public.atc_referrals (
  referred_id uuid primary key references auth.users on delete cascade,
  referrer_id uuid not null references auth.users on delete cascade,
  created_at timestamptz not null default now(),
  check (referrer_id <> referred_id)
);
create index atc_referrals_referrer on public.atc_referrals(referrer_id);
create table public.atc_test_payments (
  quote_id uuid primary key references public.atc_conversation_quotes on delete cascade,
  customer_id uuid not null references auth.users on delete cascade,
  provider_id uuid not null references auth.users on delete cascade,
  labour_cents bigint not null check (labour_cents >= 0),
  materials_cents bigint not null check (materials_cents >= 0),
  commission_bps integer not null default 200 check (commission_bps between 0 and 10000),
  commission_cents bigint generated always as ((labour_cents * commission_bps + 5000) / 10000) stored,
  total_cents bigint generated always as (labour_cents + materials_cents) stored,
  created_at timestamptz not null default now()
);
alter table public.atc_provider_verifications enable row level security;
alter table public.atc_referral_codes enable row level security;
alter table public.atc_referrals enable row level security;
alter table public.atc_test_payments enable row level security;
revoke all on public.atc_provider_verifications, public.atc_referral_codes, public.atc_referrals,
  public.atc_test_payments from public, anon, authenticated;
grant select on public.atc_provider_verifications, public.atc_referral_codes, public.atc_referrals,
  public.atc_test_payments to authenticated;
create policy atc_verification_own on public.atc_provider_verifications for select to authenticated
  using (provider_id = (select auth.uid()));
create policy atc_codes_own on public.atc_referral_codes for select to authenticated
  using (owner_id = (select auth.uid()));
create policy atc_referrals_own on public.atc_referrals for select to authenticated
  using ((select auth.uid()) in (referrer_id,referred_id));
create policy atc_payments_parties on public.atc_test_payments for select to authenticated
  using ((select auth.uid()) in (customer_id,provider_id));

create function atc_private.is_marketplace_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from atc_private.marketplace_admins where user_id = auth.uid())
$$;
create function atc_private.marketplace_admin_snapshot() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not atc_private.is_marketplace_admin() then raise exception 'Administrator access required'; end if;
  return jsonb_build_object(
    'jobs', (select coalesce(jsonb_object_agg(status, total), '{}'::jsonb) from
      (select status, count(*) total from public.atc_jobs group by status) jobs),
    'referrals', (select count(*) from public.atc_referrals),
    'test_payments', (select count(*) from public.atc_test_payments),
    'verification_queue', (select coalesce(jsonb_agg(to_jsonb(v) order by submitted_at), '[]'::jsonb)
      from (select provider_id,business_name,service,credential_reference,submitted_at
        from public.atc_provider_verifications where status = 'pending' order by submitted_at limit 100) v)
  );
end;
$$;
create function atc_private.request_verification(p_business text, p_service text, p_credential text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  insert into public.atc_provider_verifications(provider_id,business_name,service,credential_reference)
  values(auth.uid(),trim(p_business),trim(p_service),trim(p_credential))
  on conflict (provider_id) do update
    set business_name = excluded.business_name, service = excluded.service,
        credential_reference = excluded.credential_reference, status = 'pending',
        submitted_at = now(), reviewed_at = null, reviewer_id = null
    where atc_provider_verifications.status = 'declined';
  if not found then raise exception 'A pending or verified request already exists'; end if;
end;
$$;
create function atc_private.review_verification(p_provider uuid, p_approve boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not atc_private.is_marketplace_admin() then raise exception 'Administrator access required'; end if;
  if p_provider = auth.uid() or p_approve is null then raise exception 'Invalid review'; end if;
  update public.atc_provider_verifications
    set status = case when p_approve then 'verified' else 'declined' end,
        reviewed_at = now(), reviewer_id = auth.uid()
    where provider_id = p_provider and status = 'pending';
  if not found then raise exception 'Pending request not found'; end if;
  insert into public.atc_job_notifications(recipient_id,kind,reminder_key,title,body)
  values(p_provider,'verification',gen_random_uuid()::text,'Provider verification updated',
    case when p_approve then 'Your provider profile has been verified.' else 'Your request was declined. You can submit updated information.' end);
end;
$$;
create function atc_private.verified_providers(p_providers uuid[]) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select provider_id from public.atc_provider_verifications
    where auth.uid() is not null and status = 'verified' and provider_id = any(p_providers)
    and cardinality(p_providers) <= 100
$$;

create function atc_private.get_referral_code() returns text
language plpgsql security definer set search_path = '' as $$
declare result text;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  insert into public.atc_referral_codes(owner_id) values(auth.uid()) on conflict(owner_id) do nothing;
  select code into result from public.atc_referral_codes where owner_id = auth.uid();
  return result;
end;
$$;
create function atc_private.claim_referral(p_code text) returns void
language plpgsql security definer set search_path = '' as $$
declare referrer uuid;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  perform 1 from auth.users where id = auth.uid() and email_confirmed_at is not null
    and created_at > now() - interval '7 days';
  if not found then raise exception 'Referral codes are available for new, email-confirmed accounts'; end if;
  select owner_id into referrer from public.atc_referral_codes where code = lower(trim(p_code));
  if referrer is null or referrer = auth.uid() then raise exception 'Invalid referral code'; end if;
  insert into public.atc_referrals(referred_id,referrer_id) values(auth.uid(),referrer)
    on conflict(referred_id) do nothing;
  if not found then raise exception 'This account already used a referral code'; end if;
end;
$$;

create function atc_private.record_test_payment(p_quote uuid) returns public.atc_test_payments
language plpgsql security definer set search_path = '' as $$
declare result public.atc_test_payments;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  insert into public.atc_test_payments(quote_id,customer_id,provider_id,labour_cents,materials_cents)
    select q.id,t.customer_id,t.provider_id,(q.labour*100)::bigint,(q.materials*100)::bigint
    from public.atc_conversation_quotes q join public.atc_threads t on t.id = q.thread_id
    join public.atc_job_completions c on c.quote_id = q.id
    where q.id = p_quote and q.status = 'accepted' and q.provider_id = t.provider_id
      and c.completed_at is not null and t.customer_id = auth.uid()
    on conflict (quote_id) do nothing;
  select * into result from public.atc_test_payments where quote_id = p_quote and customer_id = auth.uid();
  if not found then raise exception 'A completed booking for your account is required'; end if;
  return result;
end;
$$;

create function public.atc_is_marketplace_admin() returns boolean
language sql stable set search_path = '' as $$ select atc_private.is_marketplace_admin() $$;
create function public.atc_admin_snapshot() returns jsonb
language sql stable set search_path = '' as $$ select atc_private.marketplace_admin_snapshot() $$;
create function public.atc_request_verification(p_business text,p_service text,p_credential text) returns void
language sql set search_path = '' as $$ select atc_private.request_verification(p_business,p_service,p_credential) $$;
create function public.atc_review_verification(p_provider uuid,p_approve boolean) returns void
language sql set search_path = '' as $$ select atc_private.review_verification(p_provider,p_approve) $$;
create function public.atc_verified_providers(p_providers uuid[]) returns setof uuid
language sql stable set search_path = '' as $$ select * from atc_private.verified_providers(p_providers) $$;
create function public.atc_get_referral_code() returns text
language sql set search_path = '' as $$ select atc_private.get_referral_code() $$;
create function public.atc_claim_referral(p_code text) returns void
language sql set search_path = '' as $$ select atc_private.claim_referral(p_code) $$;
create function public.atc_record_test_payment(p_quote uuid) returns public.atc_test_payments
language sql set search_path = '' as $$ select atc_private.record_test_payment(p_quote) $$;

do $$
declare fn regprocedure;
begin
  for fn in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where (n.nspname = 'atc_private' and p.proname in ('is_marketplace_admin','marketplace_admin_snapshot',
      'request_verification','review_verification','verified_providers','get_referral_code','claim_referral','record_test_payment'))
      or (n.nspname = 'public' and p.proname in ('atc_is_marketplace_admin','atc_admin_snapshot',
      'atc_request_verification','atc_review_verification','atc_verified_providers','atc_get_referral_code',
      'atc_claim_referral','atc_record_test_payment'))
  loop
    execute format('revoke execute on function %s from public, anon', fn);
    execute format('grant execute on function %s to authenticated', fn);
  end loop;
end;
$$;
