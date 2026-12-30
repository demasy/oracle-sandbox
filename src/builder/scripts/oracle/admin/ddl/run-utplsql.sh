#!/bin/bash

################################################################################
# utPLSQL Test Runner
# This script runs FROM INSIDE the Docker container
# Runs the unit tests of a schema through the utPLSQL command-line client
# (downloaded with "sandbox download utplsql") and optionally writes JUnit and
# coverage reports.
#
# USAGE:
#   run-utplsql.sh --pdb <pdb> --user <user> [--path <schema[.pkg[.test]]>]
#                  [--tags <expr>] [--junit] [--coverage] [--out <dir>]
#
# PARAMETERS:
#   --pdb       (required) PDB that holds the tests
#   --user      (required) Database user that owns the tests
#   --path      What to run: schema, schema.package or schema.package.test (default: the user's schema)
#   --tags      utPLSQL tag expression, one word, e.g. '!demo_failure'
#   --junit     Also write junit.xml
#   --coverage  Also write an HTML coverage report for the user's schema
#   --out       Folder for the reports (default /opt/oracle/test-reports/<user>-<timestamp>)
#
# PASSWORD:
#   Never a command-line flag (commands are written to the audit log).
#   SANDBOX_RUN_PASSWORD, or a hidden prompt.
#   The CLI only accepts "user/password" in its own arguments, so the password
#   is visible to "ps" of the same user inside the container while the run lasts.
#
# EXAMPLES:
#   run-utplsql.sh --pdb ROKETTO_PDB --user roketto
#   run-utplsql.sh --pdb ROKETTO_PDB --user roketto --path roketto.ut_demo_calc_numbers_pkg --junit --coverage
################################################################################

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

source "/usr/sandbox/app/system/utils/logging.sh"
source "/usr/sandbox/app/system/utils/colors.sh"
source "/usr/sandbox/app/download/utplsql-versions.sh"

REPORTS_ROOT="${SANDBOX_TEST_REPORTS:-/opt/oracle/test-reports}"

usage() {
    echo ""
    echo "Usage: $(basename "$0") --pdb <pdb> --user <user> [--path <schema[.pkg[.test]]>] [--tags <expr>] [--junit] [--coverage] [--out <dir>]"
    echo ""
    echo "  --pdb       (required) PDB that holds the tests"
    echo "  --user      (required) Database user that owns the tests"
    echo "  --path      schema, schema.package or schema.package.test (default: the user's schema)"
    echo "  --tags      Tag expression, one word, e.g. '!demo_failure'"
    echo "  --junit     Also write junit.xml"
    echo "  --coverage  Also write an HTML coverage report"
    echo "  --out       Report folder (default ${REPORTS_ROOT}/<user>-<timestamp>)"
    echo ""
    echo "Password: SANDBOX_RUN_PASSWORD, or a hidden prompt"
    echo ""
}

################################################################################
# PARSE PARAMETERS
################################################################################
INPUT_PDB=""
INPUT_USER=""
INPUT_PATH=""
INPUT_TAGS=""
INPUT_OUT=""
WANT_JUNIT=false
WANT_COVERAGE=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --pdb)      INPUT_PDB="${2:-}";  shift 2 ;;
        --user)     INPUT_USER="${2:-}"; shift 2 ;;
        --path)     INPUT_PATH="${2:-}"; shift 2 ;;
        --tags)     INPUT_TAGS="${2:-}"; shift 2 ;;
        --out)      INPUT_OUT="${2:-}";  shift 2 ;;
        --junit)    WANT_JUNIT=true;     shift ;;
        --coverage) WANT_COVERAGE=true;  shift ;;
        -h|--help)  usage; exit 0 ;;
        *)
            log_error "Unknown option: ${1%%=*}"
            usage
            exit 1 ;;
    esac
done

if [[ -z "$INPUT_PDB" || -z "$INPUT_USER" ]]; then
    log_error "--pdb and --user are required"
    usage
    exit 1
fi
if ! utplsql_name_valid "$INPUT_PDB"; then
    log_error "Invalid PDB name '$INPUT_PDB'"
    exit 1
fi
if ! utplsql_name_valid "$INPUT_USER"; then
    log_error "Invalid user '$INPUT_USER' (letters, numbers, underscore; max 30; start with a letter)"
    exit 1
fi
# path: schema[.object[.object]] and nothing else; tags: no spaces or quotes
if [[ -n "$INPUT_PATH" && ! "$INPUT_PATH" =~ ^[A-Za-z][A-Za-z0-9_#$]*(\.[A-Za-z][A-Za-z0-9_#$]*){0,2}$ ]]; then
    log_error "Invalid --path '$INPUT_PATH' (use schema, schema.package or schema.package.test)"
    exit 1
fi
if [[ -n "$INPUT_TAGS" && "$INPUT_TAGS" =~ [[:space:]\"\'\`\;\$\\] ]]; then
    log_error "Invalid --tags: no spaces, quotes or shell characters (example: '!demo_failure')"
    exit 1
fi

PDB_NAME="${INPUT_PDB^^}"
RUN_USER="${INPUT_USER,,}"
RUN_PATH="${INPUT_PATH:-$RUN_USER}"

################################################################################
# CONFIGURATION
################################################################################
DB_HOST="${SANDBOX_DB_HOST}"
DB_PORT="${SANDBOX_DB_PORT}"

MISSING_VARS=()
[[ -z "$DB_HOST" ]] && MISSING_VARS+=("SANDBOX_DB_HOST")
[[ -z "$DB_PORT" ]] && MISSING_VARS+=("SANDBOX_DB_PORT")
if [ ${#MISSING_VARS[@]} -ne 0 ]; then
    log_error "Missing required environment variables: ${MISSING_VARS[*]}"
    exit 1
fi

if [[ ! -x "$UTPLSQL_CLI_BIN" ]]; then
    log_error "The utPLSQL command-line client is not downloaded"
    log_info "Run: sandbox download utplsql"
    exit 1
fi

# Report folder (only needed for --junit / --coverage)
OUT_DIR=""
if $WANT_JUNIT || $WANT_COVERAGE; then
    OUT_DIR="${INPUT_OUT:-${REPORTS_ROOT}/${RUN_USER}-$(date +%Y%m%d-%H%M%S)}"
fi

if [[ "${SANDBOX_DRY_RUN:-0}" == "1" ]]; then
    log_info "[dry-run] Would run the tests of ${RUN_PATH} as ${RUN_USER} @ ${PDB_NAME}"
    [[ -n "$OUT_DIR" ]] && log_info "[dry-run] Reports would go to ${OUT_DIR}"
    exit 0
fi

if [[ -n "$OUT_DIR" ]]; then
    if ! mkdir -p "$OUT_DIR" 2>/dev/null || [[ ! -w "$OUT_DIR" ]]; then
        log_error "Cannot write to the report folder ${OUT_DIR}"
        log_info "On a Linux host, create the mounted folder first, then run again:"
        log_info "  mkdir -p libs/test-reports && chmod 777 libs/test-reports"
        exit 1
    fi
fi

################################################################################
# PASSWORD (never a flag)
################################################################################
RUN_PASSWORD="${SANDBOX_RUN_PASSWORD:-}"
if [[ -z "$RUN_PASSWORD" ]]; then
    if [[ ! -t 0 ]]; then
        log_error "No password: set SANDBOX_RUN_PASSWORD, or run from a terminal to be asked"
        exit 1
    fi
    read -r -s -p "  Password for ${RUN_USER}@${PDB_NAME}: " RUN_PASSWORD
    echo ""
fi
if [[ -z "$RUN_PASSWORD" ]]; then
    log_error "Empty password"
    exit 1
fi
if [[ "$RUN_PASSWORD" == *@* || "$RUN_PASSWORD" == */* ]]; then
    log_error "The CLI cannot take a password that contains '@' or '/' in its connection string"
    log_info "Run the tests from SQLcl instead: SELECT * FROM TABLE(ut.run());"
    exit 1
fi

################################################################################
# RUN
################################################################################
ARGS=("run" "${RUN_USER}/${RUN_PASSWORD}@//${DB_HOST}:${DB_PORT}/${PDB_NAME}"
      "-p=${RUN_PATH}" "-f=ut_documentation_reporter" "-s")
[[ -n "$INPUT_TAGS" ]] && ARGS+=("--tags=${INPUT_TAGS}")
$WANT_JUNIT && ARGS+=("-f=ut_junit_reporter" "-o=${OUT_DIR}/junit.xml")
if $WANT_COVERAGE; then
    mkdir -p "${OUT_DIR}/coverage"
    ARGS+=("-f=ut_coverage_html_reporter" "-o=${OUT_DIR}/coverage/index.html" "--coverage-schemes=${RUN_USER}")
fi

log_step "Running tests: ${RUN_PATH} as ${RUN_USER} @ ${PDB_NAME}"
echo ""

# When the run fails before any test starts (for example an unknown --path), the CLI prints the
# Oracle error block three times plus a Java stack trace. Show the normal output, hide that error
# block, and give the first Oracle error as one clean line. A failing or errored TEST is a normal
# result: its report (including any ORA-06512 backtrace) is shown unchanged.
STARTED_TESTS=true
CLI_LOG="$(mktemp "${TMPDIR:-/tmp}/run-utplsql.XXXXXX")" || { log_error "Cannot create a temporary file"; exit 1; }
trap 'rm -f "$CLI_LOG"' EXIT
trap 'exit 130' INT TERM HUP
"$UTPLSQL_CLI_BIN" "${ARGS[@]}" 2>&1 | tee "$CLI_LOG" | awk '
    hide { next }
    prev == "Running tests" && /^ORA-[0-9]+:/ { hide = 1; next }
    { print; fflush(); prev = $0 }'
RC=${PIPESTATUS[0]}
RUN_PASSWORD=""
echo ""

if [[ $RC -eq 0 ]]; then
    log_success "All tests passed"
else
    if grep -A1 -x 'Running tests' "$CLI_LOG" | grep -q '^ORA-[0-9]'; then
        STARTED_TESTS=false
        ORA_LINE="$(grep -Eo 'ORA-[0-9]+:.*' "$CLI_LOG" | grep -v '^ORA-06512' | head -1)"
        [[ -z "$ORA_LINE" ]] && ORA_LINE="$(grep -Eo 'ORA-[0-9]+:.*' "$CLI_LOG" | head -1)"
        [[ -n "$ORA_LINE" ]] && log_error "$ORA_LINE"
    fi
    log_error "The run ended with exit code ${RC} (failed tests, or the CLI could not connect)"
fi
rm -f "$CLI_LOG"

# Report locations are shown when the tests actually ran (also when some tests failed, which is
# when the reports are needed); not when the run failed before any test started.
if $STARTED_TESTS && [[ -n "$OUT_DIR" ]]; then
    [[ -f "${OUT_DIR}/junit.xml" ]] && log_info "JUnit:    ${OUT_DIR}/junit.xml"
    [[ -f "${OUT_DIR}/coverage/index.html" ]] && log_info "Coverage: ${OUT_DIR}/coverage/index.html"
    if [[ "$OUT_DIR" == "${REPORTS_ROOT}"/* && ( -f "${OUT_DIR}/junit.xml" || -f "${OUT_DIR}/coverage/index.html" ) ]]; then
        log_info "On the host: libs/test-reports/${OUT_DIR#${REPORTS_ROOT}/}"
    fi
fi

exit $RC
