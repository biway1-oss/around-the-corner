-- Read-only CAD fee contract tests. No production records are changed.
with cases(label, labour, materials, expected_provider, expected_customer) as (
 values ('small',2500,0,25,50),('100 boundary',10000,0,100,200),
 ('above 100',10001,0,300,200),('500 boundary',50000,0,1500,1000),
 ('above 500',50001,0,2500,1000),('materials excluded',10000,50000,500,200),
 ('materials only',0,60000,0,0),('cap boundary',250000,0,12500,5000),
 ('cap exceeded',300000,200000,15000,5000),('rounding',25,0,0,1),
 ('zero',0,0,0,0)
), calculated as (
 select *, round(labour::numeric * case when labour+materials<=10000 then .01 when labour+materials<=50000 then .03 else .05 end)::bigint as provider_fee,
 least(5000,round(labour::numeric*.02))::bigint as customer_fee from cases
)
select label, provider_fee, customer_fee,
 provider_fee=expected_provider and customer_fee=expected_customer
 and labour+materials+customer_fee=(labour+materials-provider_fee)+(provider_fee+customer_fee) as passed
from calculated;
