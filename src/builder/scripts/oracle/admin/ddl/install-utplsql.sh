#!/bin/bash

################################################################################
# utPLSQL Installer
# This script runs FROM INSIDE the Docker container
# Installs the utPLSQL unit-testing framework (downloaded with
# "sandbox download utplsql") into its own schema in a PDB, and makes it
# available to every user of that PDB (grants and synonyms for PUBLIC).
#
# USAGE:
#   install-utplsql.sh --pdb <pdb> [--schema <name>] [--tablespace <name>]
#                      [--ddl-trigger] [--force]
#
# PARAMETERS:
#   --pdb          (required) PDB to install into
#   --schema       Owner schema of the framework (default UT3)
#   --tablespace   Tablespace for the owner (default: the PDB's default permanent tablespace)
#   --ddl-trigger  Also install the DDL trigger (keeps the annotation cache current)
#   --force        Remove an existing installation first, then install again
#
# PASSWORD:
#   Never a command-line flag (commands are written to the audit log).
#   SANDBOX_UTPLSQL_PASSWORD, or a random one that is not printed (nothing needs
#   to log in as the owner; reset it with ALTER USER if you ever do).
#
# EXAMPLES:
#   install-utplsql.sh --pdb SANDBOX_PDB
#   install-utplsql.sh --pdb ROKETTO_PDB --force
################################################################################

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

source "/usr/sandbox/app/system/utils/banner.sh"
source "/usr/sandbox/app/system/utils/logging.sh"
source "/usr/sandbox/app/system/utils/colors.sh"
source "/usr/sandbox/app/download/utplsql-versions.sh"

usage() {
    echo ""
    echo "Usage: $(basename "$0") --pdb <pdb> [--schema <name>] [--tablespace <name>] [--ddl-trigger] [--force]"
    echo ""
    echo "  --pdb          (required) PDB to install into"
    echo "  --schema       Owner schema (default ${UTPLSQL_DEFAULT_SCHEMA})"
    echo "  --tablespace   Tablespace for the owner (default: the PDB's default)"
    echo "  --ddl-trigger  Also install the DDL trigger"
    echo "  --force        Remove an existing installation first"
    echo ""
    echo "Password: SANDBOX_UTPLSQL_PASSWORD, or random (not printed)"
    echo ""
}

################################################################################
# PARSE PARAMETERS
################################################################################
INPUT_PDB=""
INPUT_SCHEMA="$UTPLSQL_DEFAULT_SCHEMA"
INPUT_TBS=""
DDL_TRIGGER=false
FORCE=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --pdb)         INPUT_PDB="${2:-}";    shift 2 ;;
        --schema)      INPUT_SCHEMA="${2:-}"; shift 2 ;;
        --tablespace)  INPUT_TBS="${2:-}";    shift 2 ;;
        --ddl-trigger) DDL_TRIGGER=true;      shift ;;
        --force)       FORCE=true;            shift ;;
        -h|--help)     usage; exit 0 ;;
        *)
            log_error "Unknown option: $1"
            usage
            exit 1 ;;
    esac
done

if [[ -z "$INPUT_PDB" ]]; then
    log_error "--pdb is required"
    usage
    exit 1
fi
if ! utplsql_name_valid "$INPUT_PDB"; then
    log_error "Invalid PDB name '$INPUT_PDB'"
    exit 1
fi
if ! utplsql_name_valid "$INPUT_SCHEMA"; then
    log_error "Invalid schema '$INPUT_SCHEMA' (letters, numbers, underscore; max 30; start with a letter)"
    exit 1
fi
if [[ -n "$INPUT_TBS" ]] && ! utplsql_name_valid "$INPUT_TBS"; then
    log_error "Invalid tablespace '$INPUT_TBS'"
    exit 1
fi

PDB_NAME="${INPUT_PDB^^}"
SCHEMA="${INPUT_SCHEMA^^}"
TBS="${INPUT_TBS^^}"

if ! utplsql_schema_allowed "$SCHEMA"; then
    log_error "Schema ${SCHEMA} is protected and cannot be used as the utPLSQL owner"
    log_info "Protected: ${UTPLSQL_PROTECTED_SCHEMAS} and every Oracle-maintained schema"
    exit 1
fi

if $DDL_TRIGGER; then
    INSTALL_SCRIPT="install_headless_with_trigger.sql"
else
    INSTALL_SCRIPT="install_headless.sql"
fi

print_demasy_banner "utPLSQL Installer: ${SCHEMA} @ ${PDB_NAME}"

################################################################################
# CONFIGURATION
################################################################################
log_info "Reading configuration from environment variables..."

DB_HOST="${SANDBOX_DB_HOST}"
DB_PORT="${SANDBOX_DB_PORT}"
DB_PASSWORD="${SANDBOX_DB_PASSWORD}"
DB_SID="${SANDBOX_DB_SID}"

MISSING_VARS=()
[[ -z "$DB_HOST" ]]     && MISSING_VARS+=("SANDBOX_DB_HOST")
[[ -z "$DB_PORT" ]]     && MISSING_VARS+=("SANDBOX_DB_PORT")
[[ -z "$DB_PASSWORD" ]] && MISSING_VARS+=("SANDBOX_DB_PASSWORD")
[[ -z "$DB_SID" ]]      && MISSING_VARS+=("SANDBOX_DB_SID")
if [ ${#MISSING_VARS[@]} -ne 0 ]; then
    log_error "Missing required environment variables:"
    for var in "${MISSING_VARS[@]}"; do echo "  ✗ $var"; done
    exit 1
fi

source "$SCRIPT_DIR/utplsql-db.sh"

echo "  Local DB:      ${DB_HOST}:${DB_PORT}"
echo "  PDB:           ${PDB_NAME}"
echo "  Owner schema:  ${SCHEMA}"
echo "  Installer:     ${INSTALL_SCRIPT}"
echo "  Framework:     $(utplsql_downloaded_version core)"
echo ""

if [[ "${SANDBOX_DRY_RUN:-0}" == "1" ]]; then
    log_info "[dry-run] Would check ${PDB_NAME} is open and ${SCHEMA} is free or already a utPLSQL owner"
    log_info "[dry-run] Would run ${INSTALL_SCRIPT} ${SCHEMA} <password> <tablespace> as SYSDBA in ${PDB_NAME}"
    log_info "[dry-run] Would verify ut.version, the PUBLIC synonyms and (if downloaded) the CLI"
    exit 0
fi

################################################################################
# STEP 1: Pre-checks
################################################################################
log_section "Step 1: Checking the download and the PDB"

if [[ ! -f "$UTPLSQL_SOURCE_DIR/install_headless.sql" ]]; then
    log_error "utPLSQL is not downloaded (missing $UTPLSQL_SOURCE_DIR/install_headless.sql)"
    log_info "Download it first: sandbox download utplsql"
    exit 1
fi
log_success "Framework files found ($(utplsql_downloaded_version core))"

ut_check_pdb_open "$PDB_NAME" || exit 1

# Password for the owner
if [[ -n "${SANDBOX_UTPLSQL_PASSWORD:-}" ]]; then
    OWNER_PASSWORD="$SANDBOX_UTPLSQL_PASSWORD"
    if [[ ! "$OWNER_PASSWORD" =~ ^[A-Za-z0-9_#$]{8,30}$ ]]; then
        log_error "SANDBOX_UTPLSQL_PASSWORD must be 8-30 characters: letters, numbers, _ # \$"
        exit 1
    fi
else
    OWNER_PASSWORD="Ut1$(LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 22)"
fi

# Tablespace: never SYSTEM or SYSAUX unless asked for explicitly with --tablespace
if [[ -z "$TBS" ]]; then
    TBS_OUT=$(ut_sys_sql "$PDB_NAME" << EOF
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'TBS_DEFAULT=' || property_value FROM database_properties WHERE property_name = 'DEFAULT_PERMANENT_TABLESPACE';
SELECT 'TBS_CAND=' || tablespace_name FROM dba_tablespaces
 WHERE contents = 'PERMANENT' AND status = 'ONLINE' AND tablespace_name NOT IN ('SYSTEM', 'SYSAUX')
 ORDER BY CASE tablespace_name WHEN 'USERS' THEN 0 ELSE 1 END, tablespace_name;
EXIT
EOF
)
    TBS="$(ut_pick "$TBS_OUT" TBS_DEFAULT)"
    if [[ -z "$TBS" ]]; then
        log_error "Could not read the default tablespace of ${PDB_NAME}; pass --tablespace"
        exit 1
    fi
    if [[ "$TBS" == "SYSTEM" || "$TBS" == "SYSAUX" ]]; then
        TBS_CANDIDATES="$(echo "$TBS_OUT" | grep -o 'TBS_CAND=[^[:space:]]*' | cut -d= -f2 | tr '\n' ' ')"
        FIRST_CAND="${TBS_CANDIDATES%% *}"
        if [[ -z "$FIRST_CAND" ]]; then
            log_error "The default tablespace of ${PDB_NAME} is ${TBS} and no other permanent tablespace exists"
            log_info "Create one (sandbox create-tablespace ...) or pass --tablespace"
            exit 1
        fi
        log_warn "The default tablespace of ${PDB_NAME} is ${TBS}; using ${FIRST_CAND} instead"
        [[ "$TBS_CANDIDATES" == "$FIRST_CAND " ]] || log_info "Other choices: ${TBS_CANDIDATES}(use --tablespace to pick one)"
        TBS="$FIRST_CAND"
    else
        log_info "Tablespace: ${TBS} (default of ${PDB_NAME})"
    fi
else
    TBS_OUT=$(ut_sys_sql "$PDB_NAME" << EOF
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'TBS_COUNT=' || COUNT(*) FROM dba_tablespaces WHERE tablespace_name = '${TBS}';
EXIT
EOF
)
    if [[ "$(ut_pick "$TBS_OUT" TBS_COUNT)" != "1" ]]; then
        log_error "Tablespace ${TBS} does not exist in ${PDB_NAME}"
        exit 1
    fi
    log_info "Tablespace: ${TBS}"
fi

################################################################################
# STEP 2: State of the schema
################################################################################
log_section "Step 2: Checking ${SCHEMA}"

ut_schema_state "$PDB_NAME" "$SCHEMA" || exit 1

if [[ "$UT_MAINTAINED" == "Y" ]]; then
    log_error "${SCHEMA} is an Oracle-maintained schema and cannot be used"
    exit 1
fi

if [[ "$UT_USER_EXISTS" == "1" ]]; then
    if ! ut_is_utplsql_owner; then
        log_error "User ${SCHEMA} already exists in ${PDB_NAME} and is not a utPLSQL owner"
        log_info "Nothing was changed. Pick another name with --schema, or drop the user yourself."
        exit 1
    fi
    if [[ "$UT_FRAMEWORK" == "1" ]]; then
        if ! $FORCE; then
            log_success "utPLSQL ${UT_VERSION:-(version unknown)} is already installed in ${SCHEMA} @ ${PDB_NAME}"
            log_info "Use --force to remove it and install again"
            exit 0
        fi
        log_warn "--force: removing the existing installation in ${SCHEMA}"
    else
        log_warn "${SCHEMA} is the leftover of an incomplete install; removing it"
    fi
    ut_drop_owner "$PDB_NAME" "$SCHEMA" || exit 1
    log_success "Removed ${SCHEMA}"
else
    log_success "${SCHEMA} does not exist yet"
fi

################################################################################
# STEP 3: Install
################################################################################
log_section "Step 3: Installing utPLSQL"

INSTALL_LOG="/tmp/install-utplsql-${SCHEMA,,}.log"
log_step "Running ${INSTALL_SCRIPT} (log: ${INSTALL_LOG})..."

if ! ut_run_installer "$PDB_NAME" "$INSTALL_LOG" "${INSTALL_SCRIPT} ${SCHEMA} ${OWNER_PASSWORD} ${TBS}"; then
    log_error "The installer reported errors"
    grep -E "ORA-|SP2-|SQL Error" "$INSTALL_LOG" | head -5
    if ut_schema_state "$PDB_NAME" "$SCHEMA" && ut_is_utplsql_owner; then
        log_warn "Removing the half-installed ${SCHEMA}..."
        ut_drop_owner "$PDB_NAME" "$SCHEMA" && log_info "Cleaned up; nothing is left behind"
    else
        log_info "Nothing was created, so nothing needs cleaning up"
    fi
    exit 1
fi
log_success "Installer finished"

################################################################################
# STEP 4: Verify
################################################################################
log_section "Step 4: Verifying"

VERIFY_FAILED=false

ut_schema_state "$PDB_NAME" "$SCHEMA"
if [[ "$UT_FRAMEWORK" == "1" && -n "$UT_VERSION" ]]; then
    log_success "Level 1: ${SCHEMA}.ut.version = ${UT_VERSION}"
else
    log_error "Level 1: the framework is not usable (ut.version failed)"
    VERIFY_FAILED=true
fi

SYN_OUT=$(ut_sys_sql "$PDB_NAME" << EOF
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'SYN=' || COUNT(*) FROM dba_synonyms WHERE owner = 'PUBLIC' AND table_owner = '${SCHEMA}';
EXIT
EOF
)
SYN_COUNT="$(ut_pick "$SYN_OUT" SYN)"
if [[ -n "$SYN_COUNT" && "$SYN_COUNT" -gt 0 ]] 2>/dev/null; then
    log_success "Level 1: ${SYN_COUNT} PUBLIC synonyms point to ${SCHEMA}"
else
    log_error "Level 1: no PUBLIC synonyms for ${SCHEMA}"
    VERIFY_FAILED=true
fi

# Level 2 runs as the owner (a normal user, like anyone who runs tests later)
REP_OUT=$(ut_user_sql "$PDB_NAME" "$SCHEMA" "$OWNER_PASSWORD" << EOF
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'UT_VER=' || ut.version() FROM dual;
SELECT 'REPORTERS=' || COUNT(*) FROM TABLE(ut_runner.get_reporters_list());
EXIT
EOF
)
REP_COUNT="$(ut_pick "$REP_OUT" REPORTERS)"
if [[ -n "$REP_COUNT" && "$REP_COUNT" -gt 0 ]] 2>/dev/null; then
    log_success "Level 2: the framework runs as ${SCHEMA} ($(ut_pick "$REP_OUT" UT_VER), ${REP_COUNT} reporters available)"
else
    log_error "Level 2: the framework did not answer as ${SCHEMA}"
    echo "$REP_OUT" | grep -E "ORA-|SP2-|SQL Error" | head -3
    VERIFY_FAILED=true
fi

if $VERIFY_FAILED; then
    log_error "Verification failed. Removing ${SCHEMA} so nothing half-working is left."
    ut_drop_owner "$PDB_NAME" "$SCHEMA"
    exit 1
fi

# Level 3: the CLI, end to end (JDBC + Java + network). Only a warning if it fails.
if [[ -x "$UTPLSQL_CLI_BIN" ]]; then
    CLI_OUT="$(timeout 90 "$UTPLSQL_CLI_BIN" info "${SCHEMA}/${OWNER_PASSWORD}@//${DB_HOST}:${DB_PORT}/${PDB_NAME}" 2>&1)"
    # "utplsql info" prints a line "utPLSQL <version>" for the database framework (and says "not installed" otherwise)
    if echo "$CLI_OUT" | grep -qE "^utPLSQL [0-9]+\.[0-9]+"; then
        log_success "Level 3: the CLI reaches the framework ($(echo "$CLI_OUT" | grep -E '^utPLSQL [0-9]+\.[0-9]+' | head -1))"
    else
        log_warn "Level 3: the CLI could not confirm the framework (tests still run with ut.run in SQLcl)"
        echo "$CLI_OUT" | head -3 | sed 's/^/    /'
    fi
else
    log_info "Level 3 skipped: the CLI is not downloaded (sandbox download utplsql)"
fi

################################################################################
# DONE
################################################################################
echo ""
log_success "utPLSQL ${UT_VERSION} installed in ${SCHEMA} @ ${PDB_NAME}"
echo ""
log_warn "Access: every user in ${PDB_NAME} can run tests (grants and synonyms are for PUBLIC)."
echo ""
log_info "Try it from SQLcl, connected as any user in ${PDB_NAME}:"
echo -e "  ${CYAN}SELECT * FROM TABLE(ut.run());${NC}"
if [[ -x "$UTPLSQL_CLI_BIN" ]]; then
    log_info "CLI: ${UTPLSQL_CLI_BIN} run <user>/<password>@//${DB_HOST}:${DB_PORT}/${PDB_NAME}"
fi
log_info "Remove it with: sandbox uninstall utplsql --pdb ${PDB_NAME}$([[ "$SCHEMA" != "$UTPLSQL_DEFAULT_SCHEMA" ]] && echo " --schema ${SCHEMA}")"
echo ""
exit 0
