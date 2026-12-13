-- V118 candidate only; do not deploy before quote snapshot and refund integration.
-- CAD integer cents, full-job threshold, labour-only fee.
CREATE OR REPLACE FUNCTION atc_private.commission_bps_v118(p_labour bigint,p_materials bigint)
RETURNS integer LANGUAGE sql IMMUTABLE STRICT SET search_path TO '' AS $$
 SELECT CASE WHEN p_labour < 0 OR p_materials < 0 THEN NULL
 WHEN p_labour::numeric+p_materials <= 10000 THEN 100
 WHEN p_labour::numeric+p_materials <= 50000 THEN 300 ELSE 500 END
$$;
REVOKE ALL ON FUNCTION atc_private.commission_bps_v118(bigint,bigint) FROM PUBLIC, anon, authenticated;
