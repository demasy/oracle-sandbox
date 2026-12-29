#!/bin/bash

################################################################################
# utPLSQL Uninstaller
# This script runs FROM INSIDE the Docker container
# Removes the utPLSQL framework from a PDB: the owner schema, the PUBLIC
# synonyms, the CBAC role and the application context
# (drop_utplsql_owner.sql, which works whatever version is installed).
#
# USAGE:
#   uninstall-utplsql.sh --pdb <pdb> [--schema <name>] [--yes]
#
# PARAMETERS:
#   --pdb     (required) PDB to remove it from
#   --schema  Owner schema (default UT3)
#   --yes     Do not ask for confirmation
#
# EXAMPLES:
#   uninstall-utplsql.sh --pdb SANDBOX_PDB
#   uninstall-utplsql.sh --pdb ROKETTO_PDB --yes
################################################################################

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

source "/usr/sandbox/app/system/utils/banner.sh"
source "/usr/sandbox/app/system/utils/logging.sh"
source "/usr/sandbox/app/system/utils/colors.sh"
source "/usr/sandbox/app/download/utplsql-versions.sh"

usage() {
    echo ""
    echo "Usage: $(basename "$0") --pdb <pdb> [--schema <name>] [--yes]"
    echo ""
    echo "  --pdb     (required) PDB to remove utPLSQL from"
    echo "  --schema  Owner schema (default ${UTPLSQL_DEFAULT_SCHEMA})"
    echo "  --yes     Do not ask for confirmation"
    echo ""
}

INPUT_PDB=""
INPUT_SCHEMA="$UTPLSQL_DEFAULT_SCHEMA"
ASSUME_YES=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --pdb)       INPUT_PDB="${2:-}";    shift 2 ;;
        --schema)    INPUT_SCHEMA="${2:-}"; shift 2 ;;
        --yes|-y)    ASSUME_YES=true;       shift ;;
        -h|--help)   usage; exit 0 ;;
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
    log_error "Invalid schema '$INPUT_SCHEMA'"
    exit 1
fi

PDB_NAME="${INPUT_PDB^^}"
SCHEMA="${INPUT_SCHEMA^^}"

if ! utplsql_schema_allowed "$SCHEMA"; then
    log_error "Schema ${SCHEMA} is protected: this command will not drop it"
    log_info "Protected: ${UTPLSQL_PROTECTED_SCHEMAS} and every Oracle-maintained schema"
    exit 1
fi

print_demasy_banner "utPLSQL Uninstaller: ${SCHEMA} @ ${PDB_NAME}"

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

if [[ "${SANDBOX_DRY_RUN:-0}" == "1" ]]; then
    log_info "[dry-run] Would check ${SCHEMA} in ${PDB_NAME} is a utPLSQL owner"
    log_info "[dry-run] Would run drop_utplsql_owner.sql ${SCHEMA} as SYSDBA in ${PDB_NAME}"
    exit 0
fi

if [[ ! -f "$UTPLSQL_SOURCE_DIR/drop_utplsql_owner.sql" ]]; then
    log_error "The framework files are not downloaded (missing drop_utplsql_owner.sql)"
    log_info "Download them first: sandbox download utplsql"
    exit 1
fi

log_section "Step 1: Checking ${SCHEMA} in ${PDB_NAME}"
ut_check_pdb_open "$PDB_NAME" || exit 1
ut_schema_state "$PDB_NAME" "$SCHEMA" || exit 1

if [[ "$UT_MAINTAINED" == "Y" ]]; then
    log_error "${SCHEMA} is an Oracle-maintained schema: refusing"
    exit 1
fi
if [[ "$UT_USER_EXISTS" != "1" ]]; then
    log_info "User ${SCHEMA} does not exist in ${PDB_NAME}: nothing to remove"
    exit 0
fi
if ! ut_is_utplsql_owner; then
    log_error "User ${SCHEMA} exists but is not a utPLSQL owner: refusing to drop it"
    exit 1
fi
log_success "${SCHEMA} is a utPLSQL owner${UT_VERSION:+ (${UT_VERSION})}"

if ! $ASSUME_YES; then
    if [[ -t 0 ]]; then
        read -r -p "  Drop ${SCHEMA} and all of utPLSQL in ${PDB_NAME}? [y/N] " _answer
        [[ "$_answer" =~ ^[Yy]$ ]] || { log_info "Cancelled"; exit 0; }
    else
        log_error "Not a terminal: add --yes to confirm"
        exit 1
    fi
fi

log_section "Step 2: Removing utPLSQL"
ut_drop_owner "$PDB_NAME" "$SCHEMA" || exit 1

ut_schema_state "$PDB_NAME" "$SCHEMA" || exit 1
if [[ "$UT_USER_EXISTS" != "0" || "$UT_ROLE" != "0" ]]; then
    log_error "Something is left behind in ${PDB_NAME} (user: ${UT_USER_EXISTS}, role: ${UT_ROLE})"
    exit 1
fi

echo ""
log_success "utPLSQL removed from ${PDB_NAME}"
echo ""
exit 0
