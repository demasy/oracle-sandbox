-- ============================================================================
-- ut_demo_calc_numbers_pkg: utPLSQL tests for the number functions of demo_calc.
-- Part of the ut_demo_calc_* family (see demo_calc_install.sql). All tests pass.
--
-- Shows: suite and nested contexts, suite-level hooks (--%beforeall --%afterall
--        --%beforeeach --%aftereach), --%throws (one code, several, named),
--        --%tags, equality / range / tolerance matchers, negation, and a
--        table-driven test that reports which case failed through a message.
--
-- Run:  exec ut.run('ut_demo_calc_numbers_pkg');
-- ============================================================================
create or replace package ut_demo_calc_numbers_pkg as
  --%suite(demo_calc: numbers)
  --%suitepath(examples.demo_calc)

  --%beforeall
  procedure suite_setup;

  --%afterall
  procedure suite_teardown;

  --%beforeeach
  procedure each_setup;

  --%aftereach
  procedure each_teardown;

  --%test(The hooks ran: set-up once, then once per test)
  --%tags(fast)
  procedure hooks_ran;

  --%context(add_numbers)

  --%test(Adds two positive numbers)
  --%tags(fast)
  procedure add_positive;

  --%test(Adds a negative number)
  --%tags(fast)
  procedure add_negative;

  --%test(Returns NULL when an argument is NULL)
  --%tags(fast)
  procedure add_null;

  --%test(Result is not the wrong answer)
  procedure add_not_equal;

  --%endcontext

  --%context(divide)

  --%test(Divides two numbers)
  --%tags(fast)
  procedure divide_ok;

  --%test(Raises ORA-20001 on division by zero)
  --%throws(-20001)
  procedure divide_by_zero;

  --%test(Zero divided by a number is zero)
  procedure divide_zero_numerator;

  --%test(Accepts any of several exceptions)
  --%throws(-20001,-20002)
  procedure divide_any_of_two_errors;

  --%test(Raises a named Oracle exception)
  --%throws(no_data_found)
  procedure named_exception;

  --%endcontext

  --%context(is_even)

  --%test(Even numbers return 1)
  --%tags(fast)
  procedure even_returns_one;

  --%test(Odd numbers return 0)
  --%tags(fast)
  procedure odd_returns_zero;

  --%test(NULL returns NULL)
  procedure even_null;

  --%test(Table-driven: many values in one test, each with its own message)
  procedure even_table_driven;

  --%endcontext

  --%context(number matchers)

  --%test(Rounds to the given decimals)
  procedure round_decimals;

  --%test(Value is inside a range)
  procedure between_range;

  --%test(Greater than and less than)
  procedure greater_less;

  --%test(Greater or equal and less or equal)
  procedure greater_less_or_equal;

  --%test(Within an absolute tolerance)
  procedure within_tolerance;

  --%test(Within a percentage tolerance)
  procedure within_percent;

  --%test(Percent of a total)
  procedure percent_ok;

  --%test(Percent with a zero total raises ORA-20002)
  --%throws(-20002)
  procedure percent_zero_total;

  --%endcontext
end ut_demo_calc_numbers_pkg;
/

create or replace package body ut_demo_calc_numbers_pkg as
  g_suite_runs pls_integer := 0;
  g_each_runs  pls_integer := 0;

  procedure suite_setup is
  begin
    g_suite_runs := g_suite_runs + 1;    -- once per run
    g_each_runs  := 0;
  end suite_setup;

  procedure suite_teardown is
  begin
    null;                                -- shared clean-up, once per run
  end suite_teardown;

  procedure each_setup is
  begin
    g_each_runs := g_each_runs + 1;      -- before every test
  end each_setup;

  procedure each_teardown is
  begin
    null;                                -- after every test
  end each_teardown;

  procedure hooks_ran is
  begin
    ut.expect(g_suite_runs, 'suite set-up ran').to_be_greater_or_equal(1);
    ut.expect(g_each_runs, 'each-test set-up ran for this test').to_be_greater_or_equal(1);
  end hooks_ran;

  -- add_numbers
  procedure add_positive is
  begin
    ut.expect(demo_calc_pkg.add_numbers(2, 3)).to_equal(5);
  end add_positive;

  procedure add_negative is
  begin
    ut.expect(demo_calc_pkg.add_numbers(5, -8)).to_equal(-3);
  end add_negative;

  procedure add_null is
  begin
    ut.expect(demo_calc_pkg.add_numbers(1, null)).to_be_null();
    ut.expect(demo_calc_pkg.add_numbers(1, 1)).not_to_be_null();
  end add_null;

  procedure add_not_equal is
  begin
    ut.expect(demo_calc_pkg.add_numbers(2, 2)).not_to_equal(5);
  end add_not_equal;

  -- divide
  procedure divide_ok is
  begin
    ut.expect(demo_calc_pkg.divide(10, 4)).to_equal(2.5);
  end divide_ok;

  procedure divide_by_zero is
    l_result number;
  begin
    l_result := demo_calc_pkg.divide(1, 0);   -- must raise ORA-20001 (see --%throws)
  end divide_by_zero;

  procedure divide_zero_numerator is
  begin
    ut.expect(demo_calc_pkg.divide(0, 7)).to_equal(0);
  end divide_zero_numerator;

  procedure divide_any_of_two_errors is
    l_result number;
  begin
    l_result := demo_calc_pkg.divide(1, 0);   -- raises -20001, one of the two allowed
  end divide_any_of_two_errors;

  procedure named_exception is
    l_dummy number;
  begin
    select 1 into l_dummy from dual where 1 = 0;   -- raises NO_DATA_FOUND
  end named_exception;

  -- is_even
  procedure even_returns_one is
  begin
    ut.expect(demo_calc_pkg.is_even(10)).to_equal(1);
  end even_returns_one;

  procedure odd_returns_zero is
  begin
    ut.expect(demo_calc_pkg.is_even(7)).to_equal(0);
  end odd_returns_zero;

  procedure even_null is
  begin
    ut.expect(demo_calc_pkg.is_even(null)).to_be_null();
  end even_null;

  procedure even_table_driven is
    type t_case is record (n number, expected number);
    type t_cases is table of t_case;
    l_cases t_cases := t_cases();
    procedure add_case(p_n number, p_expected number) is
    begin
      l_cases.extend;
      l_cases(l_cases.count).n := p_n;
      l_cases(l_cases.count).expected := p_expected;
    end add_case;
  begin
    add_case(0, 1);  add_case(1, 0);  add_case(2, 1);
    add_case(-4, 1); add_case(-7, 0); add_case(1000001, 0);
    for i in 1 .. l_cases.count loop
      -- the message names the case, so a failure says exactly which input broke
      ut.expect(demo_calc_pkg.is_even(l_cases(i).n), 'is_even(' || l_cases(i).n || ')')
        .to_equal(l_cases(i).expected);
    end loop;
  end even_table_driven;

  -- number matchers
  procedure round_decimals is
  begin
    ut.expect(demo_calc_pkg.round_to(3.14159, 2)).to_equal(3.14);
    ut.expect(demo_calc_pkg.round_to(2.5)).to_equal(3);
  end round_decimals;

  procedure between_range is
  begin
    ut.expect(demo_calc_pkg.percent(30, 120)).to_be_between(0, 100);
  end between_range;

  procedure greater_less is
  begin
    ut.expect(demo_calc_pkg.add_numbers(10, 5)).to_be_greater_than(14);
    ut.expect(demo_calc_pkg.add_numbers(10, 5)).to_be_less_than(16);
  end greater_less;

  procedure greater_less_or_equal is
  begin
    ut.expect(demo_calc_pkg.add_numbers(10, 5)).to_be_greater_or_equal(15);
    ut.expect(demo_calc_pkg.add_numbers(10, 5)).to_be_less_or_equal(15);
  end greater_less_or_equal;

  procedure within_tolerance is
  begin
    ut.expect(demo_calc_pkg.divide(22, 7)).to_be_within(0.01).of_(3.1416);
  end within_tolerance;

  procedure within_percent is
  begin
    ut.expect(demo_calc_pkg.add_numbers(98, 4)).to_be_within_pct(5).of_(100);
  end within_percent;

  procedure percent_ok is
  begin
    ut.expect(demo_calc_pkg.percent(1, 3)).to_equal(33.33);
  end percent_ok;

  procedure percent_zero_total is
    l_result number;
  begin
    l_result := demo_calc_pkg.percent(1, 0);
  end percent_zero_total;
end ut_demo_calc_numbers_pkg;
/

show errors
