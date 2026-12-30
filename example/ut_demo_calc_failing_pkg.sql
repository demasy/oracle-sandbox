-- ============================================================================
-- ut_demo_calc_failing_pkg: tests that FAIL ON PURPOSE, to show what a failure looks like.
-- These are NOT a problem with the install. They are kept in their own suite path
-- (examples_failing), so ut.run('<user>:examples') and the other suites never run them.
-- Every test carries the tag demo_failure.
--
-- Run:  exec ut.run('ut_demo_calc_failing_pkg');          -- see 3 failures and 1 error
--       Use the tag to leave them out of a wider run: ut.run(a_tags => '!demo_failure')
--       (running only this suite with that tag fails, because no test is left to run)
-- ============================================================================
create or replace package ut_demo_calc_failing_pkg as
  --%suite(demo_calc: expected failures)
  --%suitepath(examples_failing)
  --%tags(demo_failure)

  --%test(FAILS: wrong value)
  procedure wrong_value;

  --%test(FAILS: wrong text, shows the diff)
  procedure wrong_text;

  --%test(FAILS: cursors differ)
  procedure cursors_differ;

  --%test(ERRORS: unexpected exception)
  procedure unexpected_error;
end ut_demo_calc_failing_pkg;
/

create or replace package body ut_demo_calc_failing_pkg as
  procedure wrong_value is
  begin
    ut.expect(demo_calc_pkg.add_numbers(2, 2), 'two plus two').to_equal(5);
  end wrong_value;

  procedure wrong_text is
  begin
    ut.expect(demo_calc_pkg.greeting('ahmed')).to_equal('Hello, Ahmed.');
  end wrong_text;

  procedure cursors_differ is
    l_actual   sys_refcursor;
    l_expected sys_refcursor;
  begin
    open l_actual   for select 1 as id, 'a' as name from dual union all select 2, 'b' from dual;
    open l_expected for select 1 as id, 'a' as name from dual union all select 2, 'x' from dual;
    ut.expect(l_actual).to_equal(l_expected);
  end cursors_differ;

  procedure unexpected_error is
    l_result number;
  begin
    l_result := demo_calc_pkg.divide(1, 0);   -- no --%throws, so this is an error, not a failure
  end unexpected_error;
end ut_demo_calc_failing_pkg;
/

show errors
