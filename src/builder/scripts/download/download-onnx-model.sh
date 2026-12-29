#!/bin/bash
# ============================================
# ONNX Embedding Model Downloader
# ============================================
# Downloads one of Oracle's pre-built ONNX models for AI Vector Search into
# the model folder that the database container can read.
#
# Usage: download-onnx-model.sh [--model <key>] [--list] [--force] [--yes]
#   --model <key>  e5-small (default) | e5-base | minilm | clip
#   --list         Show available models and which are already downloaded
#   --force        Download again even if the file exists
#   --yes          Do not ask before downloading a large model
#
# Env:
#   SANDBOX_ONNX_MODEL_DIR                    Target folder (default /opt/oracle/models)
#   SANDBOX_ONNX_DEFAULT_MODEL                Default --model (default e5-small)
#   SANDBOX_SRC_ORACLE_ONNX_MODEL_<FILE_ID>   Override a download URL, e.g. ..._E5_SMALL
#   SANDBOX_DRY_RUN=1                         Show what would happen, change nothing
#
# Offline: put the Oracle zip (for example multilingual_e5_small_augmented.zip)
# in the model folder and it is used instead of downloading.
# ============================================

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
source "/usr/sandbox/app/system/utils/colors.sh"
source "/usr/sandbox/app/system/utils/logging.sh"
source "/usr/sandbox/app/system/utils/banner.sh"
source "$SCRIPT_DIR/onnx-models.sh"

# ─── Parameters ───────────────────────────────────────────────────────────────
MODEL_KEY="$ONNX_DEFAULT_KEY"
DO_LIST=false
FORCE=false
ASSUME_YES=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --model)
            if [[ -z "${2:-}" || "$2" == --* ]]; then
                log_error "--model requires a value"
                exit 1
            fi
            MODEL_KEY="$2"; shift 2 ;;
        --list)  DO_LIST=true; shift ;;
        --force) FORCE=true; shift ;;
        --yes|-y) ASSUME_YES=true; shift ;;
        *)
            log_error "Unknown option: $1"
            echo "  Usage: sandbox download onnx-model [--model <key>] [--list] [--force] [--yes]"
            exit 1 ;;
    esac
done

MODEL_KEY="${MODEL_KEY,,}"

# ─── --list ───────────────────────────────────────────────────────────────────
show_list() {
    echo ""
    printf "  ${CYAN}%-10s %-34s %-6s %-9s %s${NC}\n" "KEY" "FILE" "DIMS" "SIZE" "STATUS"
    local key id status
    for key in $ONNX_KEYS; do
        for id in ${ONNX_KEY_FILES[$key]}; do
            if [[ -f "$ONNX_MODEL_DIR/${ONNX_FILE_NAME[$id]}" ]]; then
                status="${GREEN}downloaded${NC}"
            else
                status="not downloaded"
            fi
            printf "  %-10s %-34s %-6s %-9s %b\n" \
                "$key" "${ONNX_FILE_NAME[$id]}" "${ONNX_FILE_DIMS[$id]}" \
                "${ONNX_FILE_SIZE_MB[$id]} MB" "$status"
        done
        printf "  ${CYAN}%-10s${NC} %s\n" "" "${ONNX_KEY_LANGS[$key]}"
    done
    echo ""
    log_info "Folder: $ONNX_MODEL_DIR   (default model: $ONNX_DEFAULT_KEY)"
    echo ""
}

if $DO_LIST; then
    show_list
    exit 0
fi

print_demasy_banner "ONNX Embedding Model Downloader"
echo ""

if ! onnx_key_valid "$MODEL_KEY"; then
    log_error "Unknown model '$MODEL_KEY'"
    log_info "Valid models: $ONNX_KEYS"
    log_info "See them with: sandbox download onnx-model --list"
    exit 1
fi

FILE_IDS=${ONNX_KEY_FILES[$MODEL_KEY]}

# ─── Pre-checks ───────────────────────────────────────────────────────────────
TOTAL_MB=0
for id in $FILE_IDS; do
    TOTAL_MB=$(( TOTAL_MB + ONNX_FILE_SIZE_MB[$id] ))
done

log_info "Model:   $MODEL_KEY  (${ONNX_KEY_LANGS[$MODEL_KEY]})"
log_info "Folder:  $ONNX_MODEL_DIR"
log_info "Size:    about ${TOTAL_MB} MB download"
echo ""
log_warn "By downloading, you accept Oracle's license terms for these models"
echo ""

if [[ "${SANDBOX_DRY_RUN:-0}" == "1" ]]; then
    for id in $FILE_IDS; do
        log_info "[dry-run] Would download $(onnx_file_url "$id")"
        log_info "[dry-run] Would save ${ONNX_MODEL_DIR}/${ONNX_FILE_NAME[$id]}"
    done
    exit 0
fi

if [[ ! -d "$ONNX_MODEL_DIR" ]]; then
    log_error "Model folder does not exist: $ONNX_MODEL_DIR"
    log_info "It should be a shared mount (./libs/models in docker-compose.yml)."
    log_info "Create it on the host with: mkdir -p libs/models, then: docker compose up -d"
    exit 1
fi

if [[ ! -w "$ONNX_MODEL_DIR" ]]; then
    log_error "Model folder is not writable by $(id -un): $ONNX_MODEL_DIR"
    log_info "On Linux hosts, make the host folder writable: chmod 777 libs/models"
    exit 1
fi

# Warn before large downloads
if (( TOTAL_MB > 500 )) && ! $ASSUME_YES && ! $FORCE; then
    log_warn "This is a large model (about ${TOTAL_MB} MB)."
    log_warn "Oracle Free limits database memory, so it may fail to load or be slow."
    if [[ -t 0 ]]; then
        read -r -p "  Continue? [y/N] " _answer
        [[ "$_answer" =~ ^[Yy]$ ]] || { log_info "Cancelled"; exit 0; }
    else
        log_error "Not a terminal: add --yes to confirm the large download"
        exit 1
    fi
fi

# ─── Download one file id ─────────────────────────────────────────────────────
WORK_DIR=""
cleanup() { [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]] && rm -rf "$WORK_DIR"; }
trap cleanup EXIT

available_mb() {
    df -Pk "$ONNX_MODEL_DIR" 2>/dev/null | awk 'NR==2 {print int($4/1024)}'
}

download_one() {
    local id="$1"
    local onnx_name="${ONNX_FILE_NAME[$id]}"
    local zip_name="${ONNX_FILE_ZIP[$id]}"
    local size_mb="${ONNX_FILE_SIZE_MB[$id]}"
    local target="$ONNX_MODEL_DIR/$onnx_name"
    local url
    url="$(onnx_file_url "$id")"

    log_step "[$onnx_name]"

    if [[ -f "$target" ]] && ! $FORCE; then
        log_success "Already downloaded: $target ($(du -h "$target" | cut -f1))"
        log_info "Use --force to download again"
        return 0
    fi

    # Disk space: zip + extracted file, with margin
    local need_mb=$(( size_mb * 22 / 10 ))
    local free_mb
    free_mb="$(available_mb)"
    if [[ -n "$free_mb" ]] && (( free_mb < need_mb )); then
        log_error "Not enough disk space: need about ${need_mb} MB, free ${free_mb} MB"
        return 1
    fi

    WORK_DIR="$(mktemp -d "$ONNX_MODEL_DIR/.download.XXXXXX")" || {
        log_error "Cannot create a temporary folder in $ONNX_MODEL_DIR"
        return 1
    }

    local zip_path="$WORK_DIR/$zip_name"

    if [[ -f "$ONNX_MODEL_DIR/$zip_name" ]]; then
        log_info "Using local zip: $ONNX_MODEL_DIR/$zip_name (offline)"
        cp "$ONNX_MODEL_DIR/$zip_name" "$zip_path" || return 1
    else
        log_info "Downloading from Oracle Object Storage..."
        if ! curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 \
                  --progress-bar -o "$zip_path" "$url"; then
            log_error "Download failed"
            log_info "The link may have expired. Get a fresh one from Oracle's page:"
            log_info "  https://docs.oracle.com/en/database/oracle/oracle-database/26/vecse/import-pretrained-models-onnx-format-vector-generation-database.html"
            log_info "then set SANDBOX_SRC_ORACLE_ONNX_MODEL_${id^^}=<link>"
            log_info "Or put $zip_name in $ONNX_MODEL_DIR and run this again."
            rm -rf "$WORK_DIR"; WORK_DIR=""
            return 1
        fi
    fi

    # Sanity: zip is at least 80% of the size Oracle lists
    local zip_bytes min_bytes
    zip_bytes=$(stat -c %s "$zip_path" 2>/dev/null || wc -c < "$zip_path")
    min_bytes=$(( size_mb * 1048576 * 8 / 10 ))
    if (( zip_bytes < min_bytes )); then
        log_error "Downloaded file is too small (${zip_bytes} bytes, expected about ${size_mb} MB)"
        log_info "The link may have returned an error page instead of the model."
        rm -rf "$WORK_DIR"; WORK_DIR=""
        return 1
    fi

    log_step "Checking zip integrity..."
    if ! unzip -tq "$zip_path" > /dev/null 2>&1; then
        log_error "The zip file is damaged. Try again, or use --force."
        rm -rf "$WORK_DIR"; WORK_DIR=""
        return 1
    fi

    local onnx_list
    onnx_list="$(unzip -Z1 "$zip_path" | grep -i '\.onnx$')"
    if [[ -z "$onnx_list" || "$(echo "$onnx_list" | wc -l)" -ne 1 ]]; then
        log_error "Expected exactly one .onnx file in the zip, found:"
        echo "${onnx_list:-  (none)}"
        rm -rf "$WORK_DIR"; WORK_DIR=""
        return 1
    fi

    log_step "Extracting..."
    if ! unzip -o -j -q "$zip_path" "$onnx_list" -d "$WORK_DIR"; then
        log_error "Extraction failed"
        rm -rf "$WORK_DIR"; WORK_DIR=""
        return 1
    fi

    local extracted="$WORK_DIR/$(basename "$onnx_list")"
    if [[ "$(basename "$onnx_list")" != "$onnx_name" ]]; then
        log_info "Zip contains $(basename "$onnx_list"); saving as $onnx_name"
    fi

    chmod 644 "$extracted"
    mv -f "$extracted" "$target" || {
        log_error "Could not move the model to $target"
        rm -rf "$WORK_DIR"; WORK_DIR=""
        return 1
    }

    rm -rf "$WORK_DIR"; WORK_DIR=""
    log_success "Saved: $target ($(du -h "$target" | cut -f1), ${ONNX_FILE_DIMS[$id]} dimensions)"
    return 0
}

FAILED=0
for id in $FILE_IDS; do
    download_one "$id" || FAILED=$(( FAILED + 1 ))
    echo ""
done

if (( FAILED > 0 )); then
    log_error "$FAILED file(s) failed"
    exit 1
fi

log_success "ONNX model ready: $MODEL_KEY"
echo ""
log_info "Next step: load it into the database"
echo -e "  ${CYAN}sandbox install onnx-model --user <user> --pdb <pdb>${NC}$([[ "$MODEL_KEY" != "$ONNX_DEFAULT_KEY" ]] && echo " --model $MODEL_KEY")"
echo ""
exit 0
