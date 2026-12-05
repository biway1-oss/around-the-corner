begin;
alter table public.atc_support_cases drop constraint atc_support_cases_category_check;
alter table public.atc_support_cases add constraint atc_support_cases_category_check check(category in('Work quality','Scheduling','Payment concern','Safety or conduct','Other','Cancellation request','Payment dispute'));
create table public.atc_support_alerts(
 id uuid primary key default gen_random_uuid(),
 case_id uuid not null references public.atc_support_cases(id) on delete cascade,
 recipient_id uuid not null references auth.users(id) on delete cascade,
 status text not null check(status in('in_review','resolved')),
 created_at timestamptz not null default now(),
 read_at timestamptz
);
create index atc_support_alerts_recipient_idx on public.atc_support_alerts(recipient_id,created_at desc);
alter table public.atc_support_alerts enable row level security;
revoke all on public.atc_support_alerts from public,anon,authenticated;
grant select on public.atc_support_alerts to authenticated;
grant update(read_at) on public.atc_support_alerts to authenticated;
create policy atc_support_alerts_read on public.atc_support_alerts for select to authenticated using(recipient_id=(select auth.uid()));
create policy atc_support_alerts_mark_read on public.atc_support_alerts for update to authenticated using(recipient_id=(select auth.uid())) with check(recipient_id=(select auth.uid()));
create function atc_private.notify_support_update() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.status in('in_review','resolved') and (new.status is distinct from old.status or new.response is distinct from old.response) then
  insert into public.atc_support_alerts(case_id,recipient_id,status) values(new.id,new.reporter_id,new.status);
 end if;
 return new;
end $$;
revoke all on function atc_private.notify_support_update() from public,anon,authenticated;
create trigger atc_support_update_alert after update of status,response on public.atc_support_cases for each row execute function atc_private.notify_support_update();
commit;