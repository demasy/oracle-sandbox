-- ============================================================================
-- ut_demo_calc_dates_pkg: utPLSQL tests for days_between (dates and collections).
-- Part of the ut_demo_calc_* family (see demo_calc_install.sql). All tests pass.
--
-- Shows: date equality, plus collections compared through ANYDATA
--        (to_equal, to_have_count, to_contain, to_be_empty) for split_words.
--
-- Run:  exec ut.run('ut_demo_calc_dates_pkg');
-- ============================================================================
create or replace package ut_demo_calc_dates_pkg as
  --%suite(demo_calc: dates and collections)
  --%suitepath(examples.demo_calc)

  --%context(days_between)

  --%test(Counts whole days)
  --%tags(fast)
  procedure days_forward;

  --%test(Ignores time of day)
  procedure days_ignore_time;

  --%test(Negative when the second date is earlier)
  procedure days_backward;

  --%endcontext

  --%context(split_words: collections)

  --%test(Splits a sentence into words)
  procedure split_equal;

  --%test(Counts the words)
  procedure split_count;

  --%test(Contains a word)
  procedure split_contains;

  --%test(Empty text gives an empty list)
  procedure split_empty;

  --%endcontext
end ut_demo_calc_dates_pkg;
/

create or replace package body ut_demo_calc_dates_pkg as
  procedure days_forward is
  begin
    ut.expect(demo_calc_pkg.days_between(date '2026-01-01', date '2026-01-31')).to_equal(30);
  end days_forward;

  procedure days_ignore_time is
  begin
    ut.expect(demo_calc_pkg.days_between(
                to_date('2026-01-01 23:59', 'YYYY-MM-DD HH24:MI'),
                to_date('2026-01-02 00:01', 'YYYY-MM-DD HH24:MI'))).to_equal(1);
  end days_ignore_time;

  procedure days_backward is
  begin
    ut.expect(demo_calc_pkg.days_between(date '2026-02-10', date '2026-02-01')).to_equal(-9);
  end days_backward;

  procedure split_equal is
  begin
    ut.expect(anydata.convertCollection(demo_calc_pkg.split_words('one two three')))
      .to_equal(anydata.convertCollection(demo_str_list('one', 'two', 'three')));
  end split_equal;

  procedure split_count is
  begin
    ut.expect(anydata.convertCollection(demo_calc_pkg.split_words('a b c d'))).to_have_count(4);
  end split_count;

  procedure split_contains is
  begin
    ut.expect(anydata.convertCollection(demo_calc_pkg.split_words('red green blue')))
      .to_contain(anydata.convertCollection(demo_str_list('green')));
  end split_contains;

  procedure split_empty is
  begin
    ut.expect(anydata.convertCollection(demo_calc_pkg.split_words(null))).to_be_empty();
  end split_empty;
end ut_demo_calc_dates_pkg;
/

show errors
