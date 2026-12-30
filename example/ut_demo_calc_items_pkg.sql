-- ============================================================================
-- ut_demo_calc_items_pkg: utPLSQL tests for the data functions (table demo_items).
-- Part of the ut_demo_calc_* family (see demo_calc_install.sql). All tests pass.
--
-- Shows: data set-up with --%beforeeach and automatic rollback after each test,
--        cursors (to_equal with .exclude() / .include() / .unordered(),
--        to_have_count, to_be_empty), JSON (to_equal, to_have_count),
--        --%beforetest / --%aftertest around one test, --%rollback(manual)
--        and --%disabled.
-- Every test starts from the same three items:
--   Pen 2.50 x 4 = 10.00,  Notebook 6.00 x 2 = 12.00,  Bag 30.00 x 1 = 30.00  (total 52)
--
-- Run:  exec ut.run('ut_demo_calc_items_pkg');
-- ============================================================================
create or replace package ut_demo_calc_items_pkg as
  --%suite(demo_calc: data)
  --%suitepath(examples.demo_calc)
  --%tags(data)

  --%beforeeach
  procedure seed_items;

  --%test(Total value of the seeded items)
  procedure total_of_seed;

  --%test(Adding an item changes the total)
  procedure total_after_add;

  --%test(Empty name raises ORA-20003)
  --%throws(-20003)
  procedure add_item_no_name;

  --%context(cursors)

  --%test(Cursor equals the expected rows, ignoring the generated id)
  procedure cursor_equals;

  --%test(Cursor rows in any order, only some columns)
  procedure cursor_unordered;

  --%test(Cursor has three rows)
  procedure cursor_count;

  --%test(Cursor of an empty table is empty)
  procedure cursor_empty;

  --%endcontext

  --%context(json)

  --%test(JSON array has three elements)
  procedure json_count;

  --%test(JSON equals the expected document)
  procedure json_equals;

  --%test(JSON of an empty table is an empty array)
  procedure json_empty;

  --%endcontext

  --%context(transactions and hooks)

  --%test(clear_items returns how many it removed)
  procedure clear_count;

  --%test(Runs a hook before and after this test only)
  --%beforetest(prepare_vip)
  --%aftertest(forget_vip)
  procedure hooks_around_one_test;

  --%test(Manual rollback: the test cleans up itself)
  --%rollback(manual)
  procedure manual_rollback;

  --%test(Disabled: shows up as skipped, not as a failure)
  --%disabled(Demo of a skipped test)
  procedure skipped_test;

  --%endcontext

  -- Hooks named by --%beforetest / --%aftertest (they must be in the specification)
  procedure prepare_vip;
  procedure forget_vip;
end ut_demo_calc_items_pkg;
/

create or replace package body ut_demo_calc_items_pkg as
  g_vip_ready boolean := false;

  procedure seed_items is
    l_id number;
  begin
    l_id := demo_calc_pkg.add_item('Pen',      2.50, 4);
    l_id := demo_calc_pkg.add_item('Notebook', 6.00, 2);
    l_id := demo_calc_pkg.add_item('Bag',     30.00, 1);
  end seed_items;

  procedure total_of_seed is
  begin
    ut.expect(demo_calc_pkg.total_value).to_equal(52);
  end total_of_seed;

  procedure total_after_add is
    l_id number;
  begin
    l_id := demo_calc_pkg.add_item('Ruler', 1.25, 8);       -- 10.00
    ut.expect(demo_calc_pkg.total_value).to_equal(62);
  end total_after_add;

  procedure add_item_no_name is
    l_id number;
  begin
    l_id := demo_calc_pkg.add_item('   ', 1);               -- must raise ORA-20003
  end add_item_no_name;

  -- cursors
  procedure cursor_equals is
    l_actual   sys_refcursor;
    l_expected sys_refcursor;
  begin
    l_actual := demo_calc_pkg.items_cursor;
    open l_expected for
      select 0 as id, 'Bag'      as name, 30.00 as price, 1 as qty from dual union all
      select 0,       'Notebook',          6.00,           2        from dual union all
      select 0,       'Pen',               2.50,           4        from dual;
    -- the id is generated, so leave that column out of the comparison
    ut.expect(l_actual).to_equal(l_expected).exclude('ID');
  end cursor_equals;

  procedure cursor_unordered is
    l_actual   sys_refcursor;
    l_expected sys_refcursor;
  begin
    l_actual := demo_calc_pkg.items_cursor;
    open l_expected for
      select 'Pen' as name, 4 as qty from dual union all
      select 'Bag',         1        from dual union all
      select 'Notebook',    2        from dual;
    ut.expect(l_actual).to_equal(l_expected).include('NAME,QTY').unordered();
  end cursor_unordered;

  procedure cursor_count is
  begin
    ut.expect(demo_calc_pkg.items_cursor).to_have_count(3);
  end cursor_count;

  procedure cursor_empty is
    l_removed number;
  begin
    l_removed := demo_calc_pkg.clear_items;
    ut.expect(demo_calc_pkg.items_cursor).to_be_empty();
  end cursor_empty;

  -- json
  procedure json_count is
  begin
    ut.expect(json_element_t.parse(demo_calc_pkg.items_json)).to_have_count(3);
  end json_count;

  procedure json_equals is
  begin
    ut.expect(json_element_t.parse(demo_calc_pkg.items_json)).to_equal(json_element_t.parse(
      '[{"name":"Bag","price":30,"qty":1},{"name":"Notebook","price":6,"qty":2},{"name":"Pen","price":2.5,"qty":4}]'));
  end json_equals;

  procedure json_empty is
    l_removed number;
  begin
    l_removed := demo_calc_pkg.clear_items;
    ut.expect(json_element_t.parse(demo_calc_pkg.items_json)).to_have_count(0);
  end json_empty;

  -- transactions and hooks
  procedure clear_count is
  begin
    ut.expect(demo_calc_pkg.clear_items).to_equal(3);
  end clear_count;

  procedure prepare_vip is
  begin
    g_vip_ready := true;          -- --%beforetest: only before the one test that names it
  end prepare_vip;

  procedure forget_vip is
  begin
    g_vip_ready := false;         -- --%aftertest: and only after it
  end forget_vip;

  procedure hooks_around_one_test is
  begin
    ut.expect(g_vip_ready).to_be_true();
  end hooks_around_one_test;

  procedure manual_rollback is
    l_id number;
  begin
    -- with --%rollback(manual) utPLSQL does not roll back after this test, so the test
    -- removes its own data (a COMMIT or ROLLBACK here would make utPLSQL warn)
    l_id := demo_calc_pkg.add_item('Temporary', 100, 1);
    ut.expect(demo_calc_pkg.total_value).to_equal(152);
    delete from demo_items;
  end manual_rollback;

  procedure skipped_test is
  begin
    ut.fail('This test is disabled and never runs');
  end skipped_test;
end ut_demo_calc_items_pkg;
/

show errors
