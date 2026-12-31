-- ============================================================
-- Aggregate the local real-schema suite result
-- ============================================================

\set ON_ERROR_STOP on

\echo '--- result summary by section ---'
select section,
       count(*) as checks,
       count(*) filter (where ok) as passed,
       count(*) filter (where not ok) as failed
from harness.results
group by section
order by section;

\echo '--- failed checks (must be empty) ---'
select section, name, detail
from harness.results
where not ok
order by id;

do $$
declare
    v_failed integer;
    v_missing text;
begin
    select string_agg(s.section, ', ' order by s.section)
      into v_missing
    from (
        values ('PRE-FIX'), ('AFTER-040'), ('SEC-01'), ('F-022'),
               ('RLS'), ('DISCOVERY'), ('BLOCKS'), ('UNMATCH'), ('DELETION'),
               ('HARDEN'), ('V-05/V-06'), ('048'), ('M052')
    ) as s(section)
    where not exists (
        select 1 from harness.results r where r.section = s.section
    );

    if v_missing is not null then
        raise exception 'suite sections missing results: %', v_missing;
    end if;

    select count(*) into v_failed from harness.results where not ok;

    if v_failed > 0 then
        raise exception 'local real-schema suite FAILED: % check(s)', v_failed;
    end if;
end $$;

\echo 'LOCAL REAL-SCHEMA SUITE: PASS'
