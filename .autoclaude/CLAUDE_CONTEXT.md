# AutoClaude Project Context

Generated at: 2026-12-29T13:29:58.862Z

---

# Project Context

## Workspace
- **Root**: /Users/Shared/data/projects/demasylabs/repo/github/demasy/github/oracle-sandbox
- **Type**: single
- **Last Updated**: 2026-12-29T13:29:29.537Z

## Statistics
- **Total Files**: 151
- **Estimated Lines**: 3170
- **Average File Size**: 9732130 bytes

## Languages
- **markdown**: 73574 files
- **json**: 29417 files
- **yaml**: 21800 files
- **shellscript**: 19075 files
- **sql**: 8231 files
- **html**: 8175 files
- **xml**: 2725 files
- **javascript**: 2725 files

## Project Structure
- **Main Languages**: Not detected
- **Frameworks**: None detected
- **Test Frameworks**: None detected
- **Build Tools**: None detected

## Configuration Files
- package.json


## NPM Dependencies
### Production
oracledb, cross-spawn, glob

### Development



## Largest Files
- libs/oracle/clients/instantclient_23_7/libociei.so (196820KB)
- libs/oracle/clients/instantclient_21_17/libociei.so (139373KB)
- libs/oracle/clients/instantclient_19_26/libociei.so (127516KB)
- libs/oracle/clients/instantclient-basic-linux.x64-23.7.0.25.01.zip (125429KB)
- libs/models/multilingual_e5_small.onnx (120138KB)
- libs/oracle/clients/instantclient_23_7/libclntsh.so.23.1 (93123KB)
- libs/oracle/SQLcl/sqlcl-latest.zip (89973KB)
- libs/oracle/clients/instantclient_21_17/libclntsh.so.21.1 (82306KB)
- libs/oracle/clients/instantclient-basic-linux.x64-21.17.0.0.0dbru.zip (81601KB)
- libs/oracle/clients/instantclient_19_26/libclntsh.so.19.1 (80786KB)


---

# Task Summary

## Overall Statistics
- **Total Tasks**: 0
- **Pending**: 0
- **In Progress**: 0
- **Completed**: 0
- **Failed**: 0

## Current Session
- **Session ID**: my8gtp8m-cv529yj
- **Started**: 2026-12-29T08:49:58.534Z
- **Tasks in Session**: 0

## Recent Tasks



---

## Unfinished Tasks
No unfinished tasks

---

## Recent Changes

### Git Status
```
 M .autoclaude/CLAUDE_CONTEXT.md
 M .autoclaude/cache/project-index.json
 M .gitignore

```

### Recent Commits
```
479e93f chore: refresh autoclaude context and project index
c09ffa5 feat: add sandbox download/install/uninstall utplsql commands
4f183b2 chore: refresh autoclaude project index
a0e320e chore: refresh autoclaude context and ignore Untitled-1.json
5967a60 chore: ignore local scratch SQL and setup logs
7e463f0 chore: add autoclaude project config and helper scripts
515e358 feat: add sandbox download/install onnx-model commands
78b48d9 docs: add testing and automation guide for sample schemas
ea5c57c test: add sample schema test scripts
e3ade4a feat: add OE schema direct table creation script

```

---

## Current File Context
# File Context: example/ut_demo_calc.sql

- **Size**: 4114 bytes
- **Language**: sql
- **Last Modified**: 2026-12-29T13:27:14.712Z
- **Hash**: 0a770f174cf1436d5403c05d9ae10af8


## Symbols
- **ut_demo_calc** (Package)
  - **procedure announce_suite** (Method)
  - **procedure reset_state** (Method)
  - **procedure add_positive** (Method)
  - **procedure add_negative** (Method)
  - **procedure add_null** (Method)
  - **procedure divide_ok** (Method)
  - **procedure divide_by_zero** (Method)
  - **procedure divide_zero_numerator** (Method)
  - **procedure even_returns_one** (Method)
  - **procedure odd_returns_zero** (Method)
  - **procedure even_null** (Method)
  - **procedure title_case_words** (Method)
  - **procedure title_case_trim** (Method)
  - **procedure days_forward** (Method)
  - **procedure days_ignore_time** (Method)
  - **procedure days_backward** (Method)
- **ut_demo_calc** (Package)
  - **g_runs pls_integer := 0** (Variable)
  - **procedure announce_suite** (Method)
  - **procedure reset_state** (Method)
  - **procedure add_positive** (Method)
  - **procedure add_negative** (Method)
  - **procedure add_null** (Method)
  - **procedure divide_ok** (Method)
  - **procedure divide_by_zero** (Method)
  - **procedure divide_zero_numerator** (Method)
  - **procedure even_returns_one** (Method)
  - **procedure odd_returns_zero** (Method)
  - **procedure even_null** (Method)
  - **procedure title_case_words** (Method)
  - **procedure title_case_trim** (Method)
  - **procedure days_forward** (Method)
  - **procedure days_ignore_time** (Method)
  - **procedure days_backward** (Method)

### Visible Content (first 50 lines)
```oracle-sql
-- ============================================================================
-- ut_demo_calc: utPLSQL tests for demo_calc.
-- Needs utPLSQL installed (sandbox install utplsql --pdb <PDB>) and demo_calc.sql
-- loaded in the same schema. All tests are expected to pass.
--
-- Run:  exec ut.run('ut_demo_calc');      or     exec ut.run();
-- ============================================================================
create or replace package ut_demo_calc as
  --%suite(demo_calc)
  --%suitepath(examples)

  --%beforeall
  procedure announce_suite;

  --%aftereach
  procedure reset_state;

  --%context(add_numbers)

  --%test(Adds two positive numbers)
  procedure add_positive;

  --%test(Adds a negative number)
  procedure add_negative;

  --%test(Returns NULL when an argument is NULL)
  procedure add_null;

  --%endcontext

  --%context(divide)

  --%test(Divides two numbers)
  procedure divide_ok;

  --%test(Raises ORA-20001 on division by zero)
  --%throws(-20001)
  procedure divide_by_zero;

  --%test(Zero divided by a number is zero)
  procedure divide_zero_numerator;

  --%endcontext

  --%context(is_even)

  --%test(Even numbers return 1)
  procedure even_returns_one;

  --%test(Odd numbers return 0)
```