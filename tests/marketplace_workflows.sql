-- Run with both migrations inside a transaction and roll back the fixtures.
insert into auth.users (id, email, email_confirmed_at, created_at)
values
 ('f0000000-0000-4000-8000-000000000001','atc-fixture-customer@example.invalid', now(), now()),
 ('f0000000-0000-4000-8000-000000000002','atc-fixture-provider@example.invalid', now(), now()),
 ('f0000000-0000-4000-8000-000000000003','atc-fixture-admin@example.invalid', now(), now());
insert into atc_private.marketplace_admins values ('f0000000-0000-4000-8000-000000000003');

create function pg_temp.require(ok boolean, detail text) returns void language plpgsql as $$
begin
  if ok is distinct from true then raise exception 'Assertion failed: %', detail; end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000001',true);
insert into public.atc_jobs(id,customer_id,title,description,category,area,expiry_days)
values
 ('f1000000-0000-4000-8000-000000000001', auth.uid(),'Fixture work','Repaint fence','Painting','Amherstburg',14),
 ('f1000000-0000-4000-8000-000000000002', auth.uid(),'Fixture expiry','Mow lawn','Lawn','Amherstburg',7),
 ('f1000000-0000-4000-8000-000000000003', auth.uid(),'Fixture reminder','Trim lawn','Lawn','Amherstburg',30);
select pg_temp.require((select expires_at-created_at=interval '14 days' from public.atc_jobs where id='f1000000-0000-4000-8000-000000000001'),'expiry term');

select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000002',true);
select pg_temp.require(not public.atc_is_marketplace_admin(),'member cannot see admin tools');
select set_config('atc_fixture.code', public.atc_get_referral_code(),true);
select public.atc_request_verification('Fixture Fence Co','Fencing','Public registry #123');
select pg_temp.require((select status='pending' from public.atc_provider_verifications where provider_id=auth.uid()),'provider request created');
do $$ begin
  begin
    perform public.atc_review_verification(auth.uid(),true);
    raise exception 'expected rejection';
  exception when raise_exception then
    if sqlerrm <> 'Administrator access required' then raise; end if;
  end;
end $$;
select set_config('atc_fixture.thread',public.atc_start_job_thread('f1000000-0000-4000-8000-000000000001')::text,true);
select set_config('atc_fixture.expiring_thread',public.atc_start_job_thread('f1000000-0000-4000-8000-000000000002')::text,true);
select set_config('atc_fixture.quote',public.atc_create_quote(current_setting('atc_fixture.thread')::uuid,125.25,400,'Fixture quote')::text,true);
select set_config('atc_fixture.expiring_quote',public.atc_create_quote(current_setting('atc_fixture.expiring_thread')::uuid,1,0,'Fixture quote')::text,true);
insert into public.atc_messages(thread_id,sender_id,body)
values(current_setting('atc_fixture.thread')::uuid,auth.uid(),'Fixture message');

select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000001',true);
select public.atc_claim_referral(current_setting('atc_fixture.code'));
select pg_temp.require((select count(*)=1 from public.atc_referrals where referred_id=auth.uid()),'referral recorded');
do $$ begin
  begin
    perform public.atc_claim_referral(current_setting('atc_fixture.code'));
    raise exception 'expected rejection';
  exception when raise_exception then
    if sqlerrm <> 'This account already used a referral code' then raise; end if;
  end;
end $$;
select pg_temp.require((select count(*)=2 from public.atc_job_notifications where recipient_id=auth.uid() and job_id='f1000000-0000-4000-8000-000000000001'),'quote and message notifications');
select public.atc_mark_all_notifications_read();
select pg_temp.require((select count(*)=0 from public.atc_job_notifications where read_at is null),'notifications marked read');
select public.atc_decide_quote(current_setting('atc_fixture.quote')::uuid,true);
select public.atc_schedule_action(current_setting('atc_fixture.quote')::uuid,'propose',now()+interval '10 days');

select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000002',true);
select public.atc_schedule_action(current_setting('atc_fixture.quote')::uuid,'confirm');
select public.atc_v18_confirm_completion(current_setting('atc_fixture.quote')::uuid);
select pg_temp.require(not exists(select 1 from public.atc_job_completions where quote_id=current_setting('atc_fixture.quote')::uuid and completed_at is not null),'single confirmation is insufficient');

select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000001',true);
select public.atc_v18_confirm_completion(current_setting('atc_fixture.quote')::uuid);
select public.atc_v18_submit_review(current_setting('atc_fixture.quote')::uuid,5,'Fixture review');
select pg_temp.require((select commission_cents=251 and total_cents=52525 from public.atc_record_test_payment(current_setting('atc_fixture.quote')::uuid)),'2 percent of labour with half-cent rounding');
select public.atc_record_test_payment(current_setting('atc_fixture.quote')::uuid);
select pg_temp.require((select count(*)=1 from public.atc_test_payments where quote_id=current_setting('atc_fixture.quote')::uuid),'test payment retry is idempotent');

reset role;
update public.atc_jobs set expires_at=now()-interval '1 minute'
where id in ('f1000000-0000-4000-8000-000000000001','f1000000-0000-4000-8000-000000000002');
update public.atc_jobs set expires_at=now()+interval '1 day' where id='f1000000-0000-4000-8000-000000000003';
select atc_private.expire_jobs();
select atc_private.expire_jobs();
select pg_temp.require((select status='completed' from public.atc_jobs where id='f1000000-0000-4000-8000-000000000001'),'completed job never expires');
select pg_temp.require((select status='expired' from public.atc_jobs where id='f1000000-0000-4000-8000-000000000002'),'stale job expired');
select pg_temp.require((select status='declined' from public.atc_conversation_quotes where id=current_setting('atc_fixture.expiring_quote')::uuid),'stale quote closed');

set local role authenticated;
select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000001',true);
select pg_temp.require((select count(*)=2 from public.atc_job_notifications where recipient_id=auth.uid() and kind in ('expired','expiry_warning')),'expiration notifications deduplicate');
select public.atc_renew_job('f1000000-0000-4000-8000-000000000002');
select pg_temp.require((select status='open' and expires_at>now()+interval '6 days' from public.atc_jobs where id='f1000000-0000-4000-8000-000000000002'),'owner can renew');

select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000003',true);
select pg_temp.require(public.atc_is_marketplace_admin(),'administrator access');
select pg_temp.require(jsonb_array_length(public.atc_admin_snapshot()->'verification_queue')>0,'admin sees pending credentials');
select pg_temp.require(not exists(select 1 from public.atc_test_payments where quote_id=current_setting('atc_fixture.quote')::uuid),'unrelated account cannot read payment');
select pg_temp.require(not exists(select 1 from public.atc_job_notifications where job_id='f1000000-0000-4000-8000-000000000001'),'unrelated account cannot read notifications');
select public.atc_review_verification('f0000000-0000-4000-8000-000000000002',true);
select pg_temp.require(exists(select 1 from public.atc_verified_providers(array['f0000000-0000-4000-8000-000000000002'::uuid])),'badge reflects approved review');
select 'Marketplace workflow checks passed' as result;
