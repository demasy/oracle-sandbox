-- Removes the demo_calc sample and all its utPLSQL tests from the current schema.
-- Missing objects are skipped; a DEMO_ITEMS table that this demo did not create is kept.
whenever sqlerror continue

drop package ut_demo_calc_failing_pkg;
drop package ut_demo_calc_items_pkg;
drop package ut_demo_calc_dates_pkg;
drop package ut_demo_calc_text_pkg;
drop package ut_demo_calc_numbers_pkg;
drop package demo_calc_pkg;
drop type demo_str_list;

-- earlier versions of this demo (package names without _pkg)
drop package ut_demo_calc;
drop package ut_demo_calc_numbers;
drop package ut_demo_calc_text;
drop package ut_demo_calc_dates;
drop package ut_demo_calc_items;
drop package ut_demo_calc_failing;
drop package demo_calc;

begin
  for t in (select 1 from user_tab_comments
             where table_name = 'DEMO_ITEMS' and comments like 'utPLSQL demo%') loop
    execute immediate 'drop table demo_items purge';
  end loop;
end;
/
