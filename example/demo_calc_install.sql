-- ============================================================================
-- Loads the whole demo into the current schema: the sample package and every
-- ut_demo_calc_* test package. Needs utPLSQL (sandbox install utplsql --pdb <PDB>).
--
--   sql <user>/<password>@//sandbox-oracle-database:1521/<PDB> @demo_calc_install.sql
--
-- Then:  exec ut.run('<user>:examples');            -- the passing suites (52 tests, 1 disabled)
--        exec ut.run('ut_demo_calc_failing');       -- the expected failures
-- Remove everything with demo_calc_drop.sql.
-- ============================================================================
set define off

-- the first version of this demo had a single test package
begin
  execute immediate 'drop package ut_demo_calc';
exception when others then
  if sqlcode != -4043 then raise; end if;
end;
/

@@demo_calc.sql
@@ut_demo_calc_numbers.sql
@@ut_demo_calc_text.sql
@@ut_demo_calc_dates.sql
@@ut_demo_calc_items.sql
@@ut_demo_calc_failing.sql

prompt
prompt Invalid objects (none expected):
select object_name, object_type from user_objects
 where status = 'INVALID' and (object_name like 'DEMO%' or object_name like 'UT_DEMO%');
