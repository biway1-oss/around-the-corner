-- V118 proposed CAD commission arithmetic regression test.
-- Read-only; no payment records or schema changes.
-- Run with psql or Supabase SQL editor; every row must pass.
with cases(labour,materials,expected_bps,expected_fee) as (
 values (2500,0,100,25),(8000,2000,100,80),(8000,2001,300,240),
 (50000,0,300,1500),(50000,1,500,2500),(0,60000,500,0),
 (50,0,100,1),(1,0,100,0)
), rates as (
 select *,case when labour+materials<=10000 then 100
 when labour+materials<=50000 then 300 else 500 end as bps from cases
)
select *, (labour*bps+5000)/10000 as fee,
 bps=expected_bps and (labour*bps+5000)/10000=expected_fee as passed
from rates;
-- Integration still required: persist rate at quote acceptance, preserve
-- historical 200 bps, use stored rate for refunds, validate authorization,
-- and keep non-CAD and live payments disabled until separately approved.
