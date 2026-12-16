-- Read-only commission contract fixtures. No customer records or Stripe calls.
-- Candidate policy: tier by labour + materials, charge labour only.
-- CAD cents; do not apply these thresholds to other currencies without approval.
with fixtures(label,labour,materials,expected_bps,expected_fee) as (
 values ('zero labour',0,20000,300,0),
 ('below 100',9999,0,100,100),
 ('exactly 100',10000,0,100,100),
 ('above 100',10001,0,300,300),
 ('materials cross threshold',8000,3000,300,240),
 ('exactly 500',50000,0,300,1500),
 ('above 500',50001,0,500,2500),
 ('materials excluded',10000,50000,500,500),
 ('half cent rounding',50,0,100,1)
), rates as (
 select *,case when labour+materials<=10000 then 100 when labour+materials<=50000 then 300 else 500 end as actual_bps from fixtures
), fees as (
 select *,round(labour::numeric*actual_bps/10000)::bigint as actual_fee from rates
)
select label,expected_bps,actual_bps,expected_fee,actual_fee,
 expected_bps=actual_bps and expected_fee=actual_fee as passed from fees;
