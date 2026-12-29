#!/bin/bash
# ============================================
# utPLSQL registry (shared library)
# ============================================
# Source this file; it only defines data and helpers.
#   source /usr/sandbox/app/download/utplsql-versions.sh
#
# Used by:
#   download-utplsql.sh    (sandbox download utplsql)
#   install-utplsql.sh     (sandbox install utplsql)
#   uninstall-utplsql.sh   (sandbox uninstall utplsql)
#
# Releases:
#   core  https://github.com/utPLSQL/utPLSQL/releases
#   cli   https://github.com/utPLSQL/utPLSQL-cli/releases
#
# To move to a newer release change the two version tags below (or set
# SANDBOX_UTPLSQL_CORE_VERSION / SANDBOX_UTPLSQL_CLI_VERSION), or override the
# whole download link with SANDBOX_SRC_UTPLSQL_CORE / SANDBOX_SRC_UTPLSQL_CLI.
# ============================================

UTPLSQL_HOME="${SANDBOX_UTPLSQL_HOME:-/opt/oracle/utplsql}"

UTPLSQL_CORE_VERSION="${SANDBOX_UTPLSQL_CORE_VERSION:-v3.2.4}"
UTPLSQL_CLI_VERSION="${SANDBOX_UTPLSQL_CLI_VERSION:-v3.2.2}"

UTPLSQL_CORE_URL="${SANDBOX_SRC_UTPLSQL_CORE:-https://github.com/utPLSQL/utPLSQL/releases/download/${UTPLSQL_CORE_VERSION}/utPLSQL.zip}"
UTPLSQL_CLI_URL="${SANDBOX_SRC_UTPLSQL_CLI:-https://github.com/utPLSQL/utPLSQL-cli/releases/download/${UTPLSQL_CLI_VERSION}/utPLSQL-cli.zip}"

# Where things end up (the zips extract into utPLSQL/ and utPLSQL-cli/)
UTPLSQL_CORE_DIR="$UTPLSQL_HOME/core"
UTPLSQL_CLI_DIR="$UTPLSQL_HOME/cli"
UTPLSQL_SOURCE_DIR="$UTPLSQL_CORE_DIR/utPLSQL/source"
UTPLSQL_CLI_BIN="$UTPLSQL_CLI_DIR/utPLSQL-cli/bin/utplsql"

# Default owner schema of the framework
UTPLSQL_DEFAULT_SCHEMA="UT3"

# Schemas that must never be used (or dropped) as a utPLSQL owner. Oracle-maintained
# schemas are also refused at run time (dba_users.oracle_maintained = 'Y').
UTPLSQL_PROTECTED_SCHEMAS="SYS SYSTEM PUBLIC HR OE PM SH SANDBOX DEMASY"

# 0 = the name may be used as a utPLSQL owner, 1 = refused
utplsql_schema_allowed() {
    local name="${1^^}" p
    for p in $UTPLSQL_PROTECTED_SCHEMAS; do
        [[ "$name" == "$p" ]] && return 1
    done
    return 0
}

# Valid Oracle simple name (letters, digits, underscore; starts with a letter; max 30)
utplsql_name_valid() {
    [[ "$1" =~ ^[a-zA-Z][a-zA-Z0-9_]{0,29}$ ]]
}

# Version tag actually downloaded (written by download-utplsql.sh), or empty
utplsql_downloaded_version() {   # $1 = core | cli
    local dir
    case "$1" in
        core) dir="$UTPLSQL_CORE_DIR" ;;
        cli)  dir="$UTPLSQL_CLI_DIR" ;;
        *)    return 1 ;;
    esac
    [[ -f "$dir/.version" ]] && cat "$dir/.version"
}
