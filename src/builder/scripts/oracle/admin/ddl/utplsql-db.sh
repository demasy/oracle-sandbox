#!/bin/bash
# ============================================
# utPLSQL database helpers (shared library)
# ============================================
# Source this file after the logging helpers and utplsql-versions.sh, and after
# DB_HOST, DB_PORT and DB_PASSWORD are set.
#
# Used by:
#   install-utplsql.sh     (sandbox install utplsql)
#   uninstall-utplsql.sh   (sandbox uninstall utplsql)
# ============================================

# Returns the text after "KEY=" from a SQL result, or empty
ut_pick() { echo "$1" | grep -o "$2=[^[:space:]]*" | head -n1 | cut -d= -f2; }

# True when the output contains an Oracle or SQL*Plus/SQLcl error
ut_has_error() { echo "$1" | grep -qE "ORA-[0-9]+|SP2-[0-9]+|SQL Error|Error report"; }

# Run SQL from stdin as SYSDBA in a PDB:  ut_sys_sql <PDB> <<EOF ... EOF
ut_sys_sql() {
    sql -s "sys/\"${DB_PASSWORD}\"@//${DB_HOST}:${DB_PORT}/${1}" as sysdba 2>&1
}

# Run SQL from stdin as a normal user:  ut_user_sql <PDB> <user> <password> <<EOF ... EOF
ut_user_sql() {
    sql -s "${2}/\"${3}\"@//${DB_HOST}:${DB_PORT}/${1}" 2>&1
}

# Run one utPLSQL installer script as SYSDBA.
#   ut_run_installer <PDB> <log file> "<script.sql> <args...>"
# The installer writes temporary files (params.sql.tmp) and runs shell commands
# relative to the working folder, so it runs from a writable temporary copy of
# the framework's source folder; both the shell and SQLcl are moved there, and
# the copy is removed afterwards. The script line goes in through stdin, so
# passwords never appear in a command line.
# Returns 0 when the log shows no error.
ut_run_installer() {
    local pdb="$1" log="$2" line="$3" work rc
    work="$(mktemp -d /tmp/utplsql-src.XXXXXX)" || return 1
    cp -r "$UTPLSQL_SOURCE_DIR/." "$work/" || { rm -rf "$work"; return 1; }
    (
        cd "$work" || exit 1
        ut_sys_sql "$pdb" > "$log" <<EOF
cd ${work}
SET DEFINE ON
@${line}
EXIT
EOF
    )
    rm -rf "$work"
    ! ut_has_error "$(cat "$log")"
}

# Describe a schema in a PDB. Sets: UT_USER_EXISTS UT_MAINTAINED UT_FRAMEWORK UT_ROLE UT_VERSION
#   ut_schema_state <PDB> <SCHEMA>   (SCHEMA already validated and upper case)
ut_schema_state() {
    local pdb="$1" schema="$2" out
    out=$(ut_sys_sql "$pdb" << EOF
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'UT_USER_EXISTS=' || COUNT(*) FROM dba_users WHERE username = '${schema}';
SELECT 'UT_MAINTAINED=' || NVL(MAX(oracle_maintained), 'N') FROM dba_users WHERE username = '${schema}';
SELECT 'UT_FRAMEWORK=' || COUNT(*) FROM dba_objects WHERE owner = '${schema}' AND object_name = 'UT_RUNNER' AND object_type = 'PACKAGE';
SELECT 'UT_ROLE=' || COUNT(*) FROM dba_roles WHERE role = '${schema}_CBAC_MODIFY_OBJECTS_ROLE';
EXIT
EOF
)
    if ut_has_error "$out"; then
        log_error "Cannot read the state of ${schema} in ${pdb}"
        echo "$out" | grep -E "ORA-|SP2-|SQL Error" | head -3
        return 1
    fi
    UT_USER_EXISTS="$(ut_pick "$out" UT_USER_EXISTS)"
    UT_MAINTAINED="$(ut_pick "$out" UT_MAINTAINED)"
    UT_FRAMEWORK="$(ut_pick "$out" UT_FRAMEWORK)"
    UT_ROLE="$(ut_pick "$out" UT_ROLE)"
    UT_VERSION=""
    if [[ "$UT_FRAMEWORK" == "1" ]]; then
        # Read the version constant from the source (calling ut.version as SYS fails with
        # ORA-06598: SYS has not granted INHERIT PRIVILEGES to the invoker-rights package)
        out=$(ut_sys_sql "$pdb" << EOF
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'UT_VERSION=' || REGEXP_SUBSTR(text, 'v[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?') FROM dba_source
 WHERE owner = '${schema}' AND name = 'UT_UTILS' AND type = 'PACKAGE' AND LOWER(text) LIKE '%gc_version%' AND ROWNUM = 1;
EXIT
EOF
)
        UT_VERSION="$(ut_pick "$out" UT_VERSION)"
    fi
    return 0
}

# Is the schema (state already read) a utPLSQL owner or the leftover of one?
#   0 = yes (installed framework, or its CBAC role is there), 1 = no
ut_is_utplsql_owner() {
    [[ "$UT_USER_EXISTS" == "1" ]] || return 1
    [[ "$UT_FRAMEWORK" == "1" || "$UT_ROLE" != "0" ]]
}

# Check the PDB exists and is open (read from the root container)
ut_check_pdb_open() {
    local pdb="$1" out mode
    out=$(ut_sys_sql "${SANDBOX_DB_SID}" << EOF
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'PDB_MODE=' || REPLACE(open_mode, ' ', '_') FROM v\$pdbs WHERE name = '${pdb}';
EXIT
EOF
)
    mode="$(ut_pick "$out" PDB_MODE)"
    if [[ "$mode" != "READ_WRITE" ]]; then
        log_error "PDB ${pdb} was not found or is not open (status: ${mode:-not found})"
        return 1
    fi
    log_success "PDB ${pdb} is open (READ WRITE)"
    return 0
}

# Drop the owner with everything that belongs to it, whatever version is installed
#   ut_drop_owner <PDB> <SCHEMA>
ut_drop_owner() {
    local pdb="$1" schema="$2" log="/tmp/uninstall-utplsql-${schema,,}.log"
    if ! ut_run_installer "$pdb" "$log" "drop_utplsql_owner.sql ${schema}"; then
        log_error "drop_utplsql_owner.sql reported errors (log: ${log})"
        grep -E "ORA-|SP2-|SQL Error" "$log" | head -3
        return 1
    fi
    return 0
}
