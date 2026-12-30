-- ============================================================================
-- Loads the whole demo into the current schema: the sample package and every
-- ut_demo_calc_* test package. Needs utPLSQL (sandbox install utplsql --pdb <PDB>).
--
--   sql <user>/<password>@//sandbox-oracle-database:1521/<PDB> @demo_calc_install.sql
--
-- Then:  exec ut.run('<user>:examples');            -- the passing suites (52 tests, 1 disabled)
--        exec ut.run('ut_demo_calc_failing_pkg');       -- the expected failures
-- Remove everything with demo_calc_drop.sql.
-- ============================================================================
set define off

-- earlier versions of this demo used other package names (without _pkg); remove them
begin
  for p in (select object_name from user_objects
             where object_type = 'PACKAGE'
               and object_name in ('UT_DEMO_CALC', 'UT_DEMO_CALC_NUMBERS', 'UT_DEMO_CALC_TEXT',
                                   'UT_DEMO_CALC_DATES', 'UT_DEMO_CALC_ITEMS', 'UT_DEMO_CALC_FAILING',
                                   'DEMO_CALC')) loop
    execute immediate 'drop package ' || p.object_name;
  end loop;
end;
/

@@demo_calc_pkg.sql
@@ut_demo_calc_numbers_pkg.sql
@@ut_demo_calc_text_pkg.sql
@@ut_demo_calc_dates_pkg.sql
@@ut_demo_calc_items_pkg.sql
@@ut_demo_calc_failing_pkg.sql

prompt
prompt Invalid objects (none expected):
select object_name, object_type from user_objects
 where status = 'INVALID' and (object_name like 'DEMO%' or object_name like 'UT_DEMO%');
