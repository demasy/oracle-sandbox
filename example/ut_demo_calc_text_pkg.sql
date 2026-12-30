-- ============================================================================
-- ut_demo_calc_text_pkg: utPLSQL tests for the text functions of demo_calc.
-- Part of the ut_demo_calc_* family (see demo_calc_install.sql). All tests pass.
--
-- Shows: to_equal on text, to_be_like, to_match (regular expression),
--        BOOLEAN checks (to_be_true / to_be_false / to_be_null) and a
--        table-driven test with messages.
--
-- Run:  exec ut.run('ut_demo_calc_text_pkg');
-- ============================================================================
create or replace package ut_demo_calc_text_pkg as
  --%suite(demo_calc: text and boolean)
  --%suitepath(examples.demo_calc)

  --%test(Capitalises each word)
  --%tags(fast)
  procedure title_case_words;

  --%test(Trims surrounding spaces)
  --%tags(fast)
  procedure title_case_trim;

  --%test(Table-driven: several inputs, one test)
  procedure title_case_table_driven;

  --%test(Greeting matches a pattern with LIKE)
  procedure greeting_like;

  --%test(Greeting matches a regular expression)
  procedure greeting_regex;

  --%test(A missing name becomes guest)
  procedure greeting_default;

  --%test(A palindrome is TRUE)
  procedure palindrome_true;

  --%test(Other text is FALSE)
  procedure palindrome_false;

  --%test(No letters or digits gives NULL)
  procedure palindrome_null;
end ut_demo_calc_text_pkg;
/

create or replace package body ut_demo_calc_text_pkg as
  procedure title_case_words is
  begin
    ut.expect(demo_calc_pkg.to_title_case('hello wORLD')).to_equal('Hello World');
  end title_case_words;

  procedure title_case_trim is
  begin
    ut.expect(demo_calc_pkg.to_title_case('  oracle  ')).to_equal('Oracle');
  end title_case_trim;

  procedure title_case_table_driven is
    type t_pair is record (input varchar2(100), expected varchar2(100));
    type t_pairs is table of t_pair;
    l_pairs t_pairs := t_pairs();
    procedure add_pair(p_in varchar2, p_exp varchar2) is
    begin
      l_pairs.extend;
      l_pairs(l_pairs.count).input := p_in;
      l_pairs(l_pairs.count).expected := p_exp;
    end add_pair;
  begin
    add_pair('utplsql',      'Utplsql');
    add_pair('UNIT TESTING', 'Unit Testing');
    add_pair('plsql rocks',  'Plsql Rocks');
    for i in 1 .. l_pairs.count loop
      ut.expect(demo_calc_pkg.to_title_case(l_pairs(i).input), 'input "' || l_pairs(i).input || '"')
        .to_equal(l_pairs(i).expected);
    end loop;
  end title_case_table_driven;

  procedure greeting_like is
  begin
    ut.expect(demo_calc_pkg.greeting('ahmed')).to_be_like('Hello, %!');
  end greeting_like;

  procedure greeting_regex is
  begin
    ut.expect(demo_calc_pkg.greeting('ahmed')).to_match('^Hello, [A-Z][a-z]+!$');
  end greeting_regex;

  procedure greeting_default is
  begin
    ut.expect(demo_calc_pkg.greeting(null)).to_equal('Hello, guest!');
  end greeting_default;

  procedure palindrome_true is
  begin
    ut.expect(demo_calc_pkg.is_palindrome('A man, a plan, a canal: Panama')).to_be_true();
  end palindrome_true;

  procedure palindrome_false is
  begin
    ut.expect(demo_calc_pkg.is_palindrome('utPLSQL')).to_be_false();
  end palindrome_false;

  procedure palindrome_null is
  begin
    ut.expect(demo_calc_pkg.is_palindrome('!!!')).to_be_null();
  end palindrome_null;
end ut_demo_calc_text_pkg;
/

show errors
