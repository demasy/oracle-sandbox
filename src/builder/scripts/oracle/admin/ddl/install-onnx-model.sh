#!/bin/bash

################################################################################
# Oracle ONNX Model Installer
# This script runs FROM INSIDE the Docker container
# Loads an ONNX embedding model (downloaded with "sandbox download onnx-model")
# into a user's schema in a PDB, for Oracle AI Vector Search.
#
# USAGE:
#   install-onnx-model.sh --user <user> --pdb <pdb> [--model <key>] [--name <db_name>]
#                         [--file <file.onnx>] [--force]
#
# PARAMETERS:
#   --user   (required) Schema that will own the model
#   --pdb    (required) PDB the user lives in
#   --model  e5-small (default) | e5-base | minilm | clip
#   --name   Model name in the database (default depends on --model, e.g. E5_MULTI)
#   --file   Load your own .onnx file from the model folder instead of --model
#   --force  Drop the model first if it already exists, then load it again
#
# PASSWORD:
#   Never a command-line flag (commands are written to the audit log).
#   Read from SANDBOX_ONNX_USER_PASSWORD; otherwise asked for (hidden);
#   otherwise SANDBOX_DB_PASSWORD is used.
#
# EXAMPLES:
#   install-onnx-model.sh --user roketto --pdb ROKETTO_PDB
#   install-onnx-model.sh --user roketto --pdb ROKETTO_PDB --model minilm
#   install-onnx-model.sh --user roketto --pdb ROKETTO_PDB --force
################################################################################

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

source "/usr/sandbox/app/system/utils/banner.sh"
source "/usr/sandbox/app/system/utils/logging.sh"
source "/usr/sandbox/app/system/utils/colors.sh"
source "/usr/sandbox/app/download/onnx-models.sh"

################################################################################
# PARSE PARAMETERS
################################################################################

usage() {
    echo ""
    echo "Usage: $(basename "$0") --user <user> --pdb <pdb> [--model <key>] [--name <db_name>] [--file <file.onnx>] [--force]"
    echo ""
    echo "  --user   (required) Schema that will own the model"
    echo "  --pdb    (required) PDB the user lives in"
    echo "  --model  e5-small (default) | e5-base | minilm | clip"
    echo "  --name   Model name in the database"
    echo "  --file   Use your own .onnx file from ${ONNX_MODEL_DIR}"
    echo "  --force  Drop and reload if the model already exists"
    echo ""
    echo "Password: SANDBOX_ONNX_USER_PASSWORD, or asked for (hidden)"
    echo ""
}

INPUT_USER=""
INPUT_PDB=""
MODEL_KEY="$ONNX_DEFAULT_KEY"
INPUT_NAME=""
INPUT_FILE=""
FORCE=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)  INPUT_USER="${2:-}";  shift 2 ;;
        --pdb)   INPUT_PDB="${2:-}";   shift 2 ;;
        --model) MODEL_KEY="${2:-}";   shift 2 ;;
        --name)  INPUT_NAME="${2:-}";  shift 2 ;;
        --file)  INPUT_FILE="${2:-}";  shift 2 ;;
        --force) FORCE=true;           shift ;;
        -h|--help) usage; exit 0 ;;
        *)
            log_error "Unknown option: $1"
            usage
            exit 1 ;;
    esac
done

if [[ -z "$INPUT_USER" || -z "$INPUT_PDB" ]]; then
    log_error "--user and --pdb are required"
    usage
    exit 1
fi

if [[ ! "$INPUT_USER" =~ ^[a-zA-Z][a-zA-Z0-9_]{0,29}$ ]]; then
    log_error "Invalid user '$INPUT_USER' (letters, numbers, underscore; max 30; start with a letter)"
    exit 1
fi
if [[ ! "$INPUT_PDB" =~ ^[a-zA-Z][a-zA-Z0-9_]{0,29}$ ]]; then
    log_error "Invalid PDB name '$INPUT_PDB'"
    exit 1
fi

USER_NAME="${INPUT_USER^^}"
PDB_NAME="${INPUT_PDB^^}"
MODEL_KEY="${MODEL_KEY,,}"

# Build the list of "file|dbname|dims|id" entries to load
ENTRIES=()
if [[ -n "$INPUT_FILE" ]]; then
    if [[ ! "$INPUT_FILE" =~ ^[a-zA-Z0-9._-]+\.onnx$ ]]; then
        log_error "Invalid --file '$INPUT_FILE' (a plain file name ending in .onnx)"
        exit 1
    fi
    _default_name="$(basename "$INPUT_FILE" .onnx | tr '[:lower:]-.' '[:upper:]__')"
    _name="${INPUT_NAME:-$_default_name}"
    ENTRIES+=("${INPUT_FILE}|${_name^^}||custom")
else
    if ! onnx_key_valid "$MODEL_KEY"; then
        log_error "Unknown model '$MODEL_KEY'"
        log_info "Valid models: $ONNX_KEYS"
        exit 1
    fi
    _ids=(${ONNX_KEY_FILES[$MODEL_KEY]})
    if [[ -n "$INPUT_NAME" && ${#_ids[@]} -gt 1 ]]; then
        log_error "--name cannot be used with '$MODEL_KEY' because it loads ${#_ids[@]} models"
        exit 1
    fi
    for _id in "${_ids[@]}"; do
        _name="${INPUT_NAME:-${ONNX_FILE_DBNAME[$_id]}}"
        ENTRIES+=("${ONNX_FILE_NAME[$_id]}|${_name^^}|${ONNX_FILE_DIMS[$_id]}|${_id}")
    done
fi

for _e in "${ENTRIES[@]}"; do
    _n="$(echo "$_e" | cut -d'|' -f2)"
    if [[ ! "$_n" =~ ^[A-Z][A-Z0-9_]{0,29}$ ]]; then
        log_error "Invalid model name '$_n' (letters, numbers, underscore; max 30)"
        exit 1
    fi
done

print_demasy_banner "ONNX Model Installer: ${USER_NAME} @ ${PDB_NAME}"

################################################################################
# CONFIGURATION
################################################################################
log_info "Reading configuration from environment variables..."

DB_HOST="${SANDBOX_DB_HOST}"
DB_PORT="${SANDBOX_DB_PORT}"
DB_PASSWORD="${SANDBOX_DB_PASSWORD}"
DB_SID="${SANDBOX_DB_SID}"
MODEL_DIR_PATH="$ONNX_MODEL_DIR"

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

echo "  Local DB:      ${DB_HOST}:${DB_PORT}"
echo "  PDB:           ${PDB_NAME}"
echo "  Model owner:   ${USER_NAME}"
echo "  Model folder:  ${MODEL_DIR_PATH}"
for _e in "${ENTRIES[@]}"; do
    echo "  Model:         $(echo "$_e" | cut -d'|' -f1)  ->  $(echo "$_e" | cut -d'|' -f2)"
done
echo ""

if [[ "${SANDBOX_DRY_RUN:-0}" == "1" ]]; then
    log_info "[dry-run] Would create directory MODEL_DIR as ${MODEL_DIR_PATH} in ${PDB_NAME}"
    log_info "[dry-run] Would grant READ on MODEL_DIR and CREATE MINING MODEL to ${USER_NAME}"
    for _e in "${ENTRIES[@]}"; do
        log_info "[dry-run] Would load $(echo "$_e" | cut -d'|' -f1) as $(echo "$_e" | cut -d'|' -f2) (owner ${USER_NAME})"
    done
    exit 0
fi

# Password for the model owner
USER_PASSWORD="${SANDBOX_ONNX_USER_PASSWORD:-}"
if [[ -z "$USER_PASSWORD" ]]; then
    if [[ -t 0 ]]; then
        read -r -s -p "  Password for ${USER_NAME} (Enter = use the sandbox database password): " USER_PASSWORD
        echo ""
    fi
    if [[ -z "$USER_PASSWORD" ]]; then
        USER_PASSWORD="$DB_PASSWORD"
        log_info "Using SANDBOX_DB_PASSWORD as the password for ${USER_NAME}"
    fi
fi

SYS_CONN="system/\"${DB_PASSWORD}\"@//${DB_HOST}:${DB_PORT}/${PDB_NAME}"
USER_CONN="${USER_NAME}/\"${USER_PASSWORD}\"@//${DB_HOST}:${DB_PORT}/${PDB_NAME}"

# Returns the text after "KEY=" from a SQL result, or empty
pick() { echo "$1" | grep -o "$2=[^[:space:]]*" | head -n1 | cut -d= -f2; }
has_error() { echo "$1" | grep -qE "ORA-[0-9]+|SP2-[0-9]+|SQL Error"; }

################################################################################
# STEP 1: Check the PDB is open and the user exists
################################################################################
log_section "Step 1: Checking PDB and user"

PDB_STATUS=$(sql -s sys/"${DB_PASSWORD}"@//${DB_HOST}:${DB_PORT}/${DB_SID} as sysdba << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'PDB_MODE=' || REPLACE(open_mode, ' ', '_') FROM v\$pdbs WHERE name = '${PDB_NAME}';
EXIT
EOF
)
PDB_MODE="$(pick "$PDB_STATUS" PDB_MODE)"
if [[ "$PDB_MODE" != "READ_WRITE" ]]; then
    log_error "PDB ${PDB_NAME} was not found or is not open (status: ${PDB_MODE:-not found})"
    exit 1
fi
log_success "PDB ${PDB_NAME} is open (READ WRITE)"

USER_CHECK=$(sql -s "$SYS_CONN" << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'USER_COUNT=' || COUNT(*) FROM dba_users WHERE username = '${USER_NAME}';
EXIT
EOF
)
if has_error "$USER_CHECK"; then
    log_error "Cannot connect as SYSTEM to ${PDB_NAME}"
    echo "$USER_CHECK" | grep -E "ORA-|SP2-" | head -3
    exit 1
fi
if [[ "$(pick "$USER_CHECK" USER_COUNT)" != "1" ]]; then
    log_error "User ${USER_NAME} does not exist in ${PDB_NAME}"
    log_info "Create it first: create-user.sh ${INPUT_USER} <password> ${PDB_NAME}"
    exit 1
fi
log_success "User ${USER_NAME} exists in ${PDB_NAME}"

################################################################################
# STEP 2: Directory and privileges (as SYSTEM)
################################################################################
log_section "Step 2: Creating MODEL_DIR and granting privileges"

SETUP_OUT=$(sql -s "$SYS_CONN" << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
CREATE OR REPLACE DIRECTORY MODEL_DIR AS '${MODEL_DIR_PATH}';
GRANT READ ON DIRECTORY MODEL_DIR TO ${USER_NAME};
GRANT CREATE MINING MODEL TO ${USER_NAME};
SELECT 'SETUP=OK' FROM dual;
EXIT
EOF
)
if has_error "$SETUP_OUT" || [[ "$(pick "$SETUP_OUT" SETUP)" != "OK" ]]; then
    log_error "Could not create the directory or grant privileges"
    echo "$SETUP_OUT" | grep -E "ORA-|SP2-" | head -3
    exit 1
fi
log_success "MODEL_DIR -> ${MODEL_DIR_PATH}"
log_success "Granted READ on MODEL_DIR and CREATE MINING MODEL to ${USER_NAME}"

################################################################################
# STEP 3: Check each file exists as the DATABASE sees it
################################################################################
log_section "Step 3: Checking model files (as seen by the database)"

for _e in "${ENTRIES[@]}"; do
    _file="$(echo "$_e" | cut -d'|' -f1)"
    _id="$(echo "$_e" | cut -d'|' -f4)"
    _key_hint="$MODEL_KEY"
    FILE_OUT=$(sql -s "$SYS_CONN" << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF SERVEROUTPUT ON
DECLARE
  f BFILE := BFILENAME('MODEL_DIR', '${_file}');
BEGIN
  IF DBMS_LOB.FILEEXISTS(f) = 1 THEN
    DBMS_OUTPUT.PUT_LINE('FILE=FOUND');
  ELSE
    DBMS_OUTPUT.PUT_LINE('FILE=MISSING');
  END IF;
END;
/
EXIT
EOF
    )
    if [[ "$(pick "$FILE_OUT" FILE)" != "FOUND" ]]; then
        log_error "The database cannot see ${_file} in ${MODEL_DIR_PATH}"
        if [[ -n "$INPUT_FILE" ]]; then
            log_info "Put the file in ./libs/models on the host (the database mounts it read-only)."
        else
            log_info "Download it first: sandbox download onnx-model --model ${_key_hint}"
        fi
        log_info "If the file is there, check the database container mounts ./libs/models (docker compose up -d)."
        has_error "$FILE_OUT" && echo "$FILE_OUT" | grep -E "ORA-|SP2-" | head -3
        exit 1
    fi
    _size="$(du -h "${MODEL_DIR_PATH}/${_file}" 2>/dev/null | cut -f1)"
    log_success "Found ${_file}${_size:+ ($_size)}"
    _bytes="$(stat -c %s "${MODEL_DIR_PATH}/${_file}" 2>/dev/null || echo 0)"
    if (( _bytes > 500000000 )); then
        log_warn "${_file} is over 500 MB. Oracle Free limits database memory, so loading may fail or be slow."
    fi
done

################################################################################
# STEP 4: Load each model as the owner
################################################################################
log_section "Step 4: Loading model(s) into ${USER_NAME}"

LOADED_NAMES=()
for _e in "${ENTRIES[@]}"; do
    _file="$(echo "$_e" | cut -d'|' -f1)"
    _name="$(echo "$_e" | cut -d'|' -f2)"

    EXISTS_OUT=$(sql -s "$USER_CONN" << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'MODEL_COUNT=' || COUNT(*) FROM user_mining_models WHERE model_name = '${_name}';
EXIT
EOF
    )
    if has_error "$EXISTS_OUT" || [[ -z "$(pick "$EXISTS_OUT" MODEL_COUNT)" ]]; then
        log_error "Cannot connect as ${USER_NAME} to ${PDB_NAME} (wrong password?)"
        log_info "Set the password with: export SANDBOX_ONNX_USER_PASSWORD=<password>"
        echo "$EXISTS_OUT" | grep -E "ORA-|SP2-" | head -3
        exit 1
    fi

    if [[ "$(pick "$EXISTS_OUT" MODEL_COUNT)" != "0" ]]; then
        if ! $FORCE; then
            log_success "Model ${_name} already exists for ${USER_NAME} - nothing to load"
            log_info "Use --force to drop it and load it again"
            LOADED_NAMES+=("$_name")
            continue
        fi
        log_warn "Model ${_name} exists - dropping it (--force)"
        DROP_OUT=$(sql -s "$USER_CONN" << EOF 2>&1
SET FEEDBACK OFF
BEGIN
  DBMS_VECTOR.DROP_ONNX_MODEL(model_name => '${_name}', force => TRUE);
END;
/
EXIT
EOF
        )
        if has_error "$DROP_OUT"; then
            log_error "Could not drop ${_name}"
            echo "$DROP_OUT" | grep -E "ORA-|SP2-" | head -3
            exit 1
        fi
    fi

    log_step "Loading ${_file} as ${_name} (this can take a minute)..."
    LOAD_OUT=$(sql -s "$USER_CONN" << EOF 2>&1
SET FEEDBACK OFF
BEGIN
  DBMS_VECTOR.LOAD_ONNX_MODEL(
    directory  => 'MODEL_DIR',
    file_name  => '${_file}',
    model_name => '${_name}');
END;
/
EXIT
EOF
    )
    if has_error "$LOAD_OUT"; then
        log_error "Loading ${_file} failed"
        echo "$LOAD_OUT" | grep -E "ORA-|SP2-|SQL Error" | head -5
        log_info "Check: file permissions (chmod 644), enough database memory, and that the file is Oracle's augmented ONNX format."
        exit 1
    fi
    log_success "Loaded ${_name}"
    LOADED_NAMES+=("$_name")
done

################################################################################
# STEP 5: Verify
################################################################################
log_section "Step 5: Verifying"

for _e in "${ENTRIES[@]}"; do
    _name="$(echo "$_e" | cut -d'|' -f2)"
    _dims_expected="$(echo "$_e" | cut -d'|' -f3)"
    _id="$(echo "$_e" | cut -d'|' -f4)"

    LIST_OUT=$(sql -s "$USER_CONN" << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'MODEL_COUNT=' || COUNT(*) FROM user_mining_models WHERE model_name = '${_name}';
EXIT
EOF
    )
    if [[ "$(pick "$LIST_OUT" MODEL_COUNT)" != "1" ]]; then
        log_error "Model ${_name} is not listed in USER_MINING_MODELS"
        exit 1
    fi

    # The CLIP image model takes images, not text, so it cannot be tested with a sentence
    if [[ "$_id" == "clip_img" ]]; then
        log_success "${_name} is registered (image model: not tested with text)"
        continue
    fi

    DIM_OUT=$(sql -s "$USER_CONN" << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF
SELECT 'DIMS=' || VECTOR_DIMENSION_COUNT(VECTOR_EMBEDDING(${_name} USING 'test' AS data)) FROM dual;
EXIT
EOF
    )
    _dims="$(pick "$DIM_OUT" DIMS)"
    if has_error "$DIM_OUT" || [[ -z "$_dims" ]]; then
        log_error "Model ${_name} is loaded but a test embedding failed"
        echo "$DIM_OUT" | grep -E "ORA-|SP2-" | head -3
        exit 1
    fi
    if [[ -n "$_dims_expected" && "$_dims" != "$_dims_expected" ]]; then
        log_error "Model ${_name} returned ${_dims} dimensions, expected ${_dims_expected}"
        exit 1
    fi
    log_success "${_name}: test embedding returned ${_dims} dimensions"
    LAST_DIMS="$_dims"
done

################################################################################
# STEP 6: Warn about vector columns with a different size
################################################################################
if [[ -n "${LAST_DIMS:-}" ]]; then
    MISMATCH_OUT=$(sql -s "$USER_CONN" << EOF 2>&1
SET PAGESIZE 0 FEEDBACK OFF HEADING OFF LINESIZE 200
SELECT 'COLUMN=' || table_name || '.' || column_name || '(' || vector_info || ')'
  FROM user_tab_cols
 WHERE data_type = 'VECTOR'
   AND REGEXP_SUBSTR(vector_info, '[0-9]+') <> '${LAST_DIMS}';
EXIT
EOF
    )
    if ! has_error "$MISMATCH_OUT" && echo "$MISMATCH_OUT" | grep -q "COLUMN="; then
        log_warn "These vector columns in ${USER_NAME} do not match ${LAST_DIMS} dimensions:"
        echo "$MISMATCH_OUT" | grep -o "COLUMN=.*" | sed 's/COLUMN=/    /'
        log_warn "Embeddings from this model cannot be stored in or compared with them."
        log_warn "They must be rebuilt with the new size. This script never changes your tables."
    fi
fi

################################################################################
# DONE
################################################################################
log_section "Done!"
log_success "ONNX model installed for ${USER_NAME} in ${PDB_NAME}"
echo ""
for _n in "${LOADED_NAMES[@]}"; do
    echo "   Model:  ${_n}"
done
echo ""
echo "   Try it (as ${USER_NAME}):"
echo "     SELECT VECTOR_EMBEDDING(${LOADED_NAMES[0]} USING 'passage: hello' AS data) FROM dual;"
echo ""
echo "   Remove it later:"
echo "     EXEC DBMS_VECTOR.DROP_ONNX_MODEL('${LOADED_NAMES[0]}', TRUE);"
echo ""
exit 0
