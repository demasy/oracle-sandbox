#!/bin/bash
# ============================================
# utPLSQL Downloader
# ============================================
# Downloads the utPLSQL unit-testing framework (core) and its command-line
# runner (CLI) into /opt/oracle/utplsql inside the server container.
#
# Usage: download-utplsql.sh [--core-only] [--force]
#   --core-only   Download only the database framework, not the CLI
#   --force       Download again even if the same version is already there
#
# Env:
#   SANDBOX_UTPLSQL_HOME            Target folder (default /opt/oracle/utplsql)
#   SANDBOX_UTPLSQL_CORE_VERSION    Core release tag (default in utplsql-versions.sh)
#   SANDBOX_UTPLSQL_CLI_VERSION     CLI release tag
#   SANDBOX_SRC_UTPLSQL_CORE        Full download link for the core zip
#   SANDBOX_SRC_UTPLSQL_CLI         Full download link for the CLI zip
#   SANDBOX_DRY_RUN=1               Show what would happen, change nothing
#
# Offline: put utPLSQL.zip and/or utPLSQL-cli.zip in the target folder and they
# are used instead of downloading (the checksum is skipped for local zips).
# ============================================

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
source "/usr/sandbox/app/system/utils/colors.sh"
source "/usr/sandbox/app/system/utils/logging.sh"
source "/usr/sandbox/app/system/utils/banner.sh"
source "$SCRIPT_DIR/utplsql-versions.sh"

# ─── Parameters ───────────────────────────────────────────────────────────────
CORE_ONLY=false
FORCE=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --core-only) CORE_ONLY=true; shift ;;
        --force)     FORCE=true; shift ;;
        -h|--help)
            echo "Usage: sandbox download utplsql [--core-only] [--force]"
            exit 0 ;;
        *)
            log_error "Unknown option: $1"
            echo "  Usage: sandbox download utplsql [--core-only] [--force]"
            exit 1 ;;
    esac
done

print_demasy_banner "utPLSQL Downloader"
echo ""

log_info "Core:    utPLSQL ${UTPLSQL_CORE_VERSION}"
$CORE_ONLY || log_info "CLI:     utPLSQL-cli ${UTPLSQL_CLI_VERSION}"
log_info "Folder:  ${UTPLSQL_HOME}"
echo ""
log_warn "utPLSQL is open source (Apache License 2.0): https://github.com/utPLSQL/utPLSQL"
echo ""

if [[ "${SANDBOX_DRY_RUN:-0}" == "1" ]]; then
    log_info "[dry-run] Would download ${UTPLSQL_CORE_URL}"
    log_info "[dry-run] Would verify its .sha256 and extract to ${UTPLSQL_CORE_DIR}"
    if ! $CORE_ONLY; then
        log_info "[dry-run] Would download ${UTPLSQL_CLI_URL}"
        log_info "[dry-run] Would verify its .sha256 and extract to ${UTPLSQL_CLI_DIR}"
    fi
    exit 0
fi

mkdir -p "$UTPLSQL_HOME" 2>/dev/null
if [[ ! -d "$UTPLSQL_HOME" || ! -w "$UTPLSQL_HOME" ]]; then
    log_error "Folder is missing or not writable by $(id -un): $UTPLSQL_HOME"
    log_info "It is created by the image build; rebuild with: docker compose build sandbox-oracle-server"
    exit 1
fi

# ─── Helpers ──────────────────────────────────────────────────────────────────
WORK_DIR=""
cleanup() { [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]] && rm -rf "$WORK_DIR"; }
trap cleanup EXIT

fail_cleanup() { rm -rf "$WORK_DIR"; WORK_DIR=""; }

available_mb() {
    df -Pk "$UTPLSQL_HOME" 2>/dev/null | awk 'NR==2 {print int($4/1024)}'
}

# Compare the zip with the SHA-256 published next to it ("SHA256 (file) = <hash>"
# or "<hash>  file"; the hash is the 64-hex-digit token).
verify_checksum() {   # $1 zip path   $2 url of the zip   $3 label
    local zip="$1" url="$2" label="$3" sha_file expected actual
    sha_file="$WORK_DIR/$(basename "$zip").sha256"
    if ! curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$sha_file" "${url}.sha256"; then
        log_warn "No checksum file found for ${label}; skipping the checksum check"
        return 0
    fi
    expected="$(grep -oE '[0-9a-fA-F]{64}' "$sha_file" | head -n1 | tr 'A-F' 'a-f')"
    if [[ -z "$expected" ]]; then
        log_warn "Checksum file for ${label} has an unexpected format; skipping the checksum check"
        return 0
    fi
    actual="$(sha256sum "$zip" | cut -d' ' -f1)"
    if [[ "$expected" != "$actual" ]]; then
        log_error "Checksum mismatch for ${label}"
        log_info "  expected: $expected"
        log_info "  actual:   $actual"
        return 1
    fi
    log_success "Checksum OK (${label})"
    return 0
}

# download_component <label> <version> <url> <dest dir> <top folder in the zip> <marker file inside it> <zip name>
download_component() {
    local label="$1" version="$2" url="$3" dest="$4" top="$5" marker="$6" zip_name="$7"
    local have
    have="$(utplsql_downloaded_version "$([[ "$dest" == "$UTPLSQL_CORE_DIR" ]] && echo core || echo cli)")"

    log_step "[$label ${version}]"

    if [[ "$have" == "$version" && -e "$dest/$top/$marker" ]] && ! $FORCE; then
        log_success "Already downloaded: $dest/$top (${have})"
        log_info "Use --force to download again"
        return 0
    fi
    [[ -n "$have" && "$have" != "$version" ]] && log_info "Replacing ${have} with ${version}"

    local free_mb
    free_mb="$(available_mb)"
    if [[ -n "$free_mb" ]] && (( free_mb < 200 )); then
        log_error "Not enough disk space: free ${free_mb} MB, need about 200 MB"
        return 1
    fi

    WORK_DIR="$(mktemp -d "$UTPLSQL_HOME/.download.XXXXXX")" || {
        log_error "Cannot create a temporary folder in $UTPLSQL_HOME"
        return 1
    }
    local zip_path="$WORK_DIR/$zip_name"

    if [[ -f "$UTPLSQL_HOME/$zip_name" ]]; then
        log_info "Using local zip: $UTPLSQL_HOME/$zip_name (offline, checksum skipped)"
        cp "$UTPLSQL_HOME/$zip_name" "$zip_path" || { fail_cleanup; return 1; }
    else
        log_info "Downloading ${url}"
        if ! curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 \
                  --progress-bar -o "$zip_path" "$url"; then
            log_error "Download failed"
            log_info "Check the version tag, or set the link yourself:"
            log_info "  SANDBOX_SRC_UTPLSQL_$([[ "$label" == core ]] && echo CORE || echo CLI)=<link to ${zip_name}>"
            log_info "Or put ${zip_name} in ${UTPLSQL_HOME} and run this again."
            fail_cleanup
            return 1
        fi
        verify_checksum "$zip_path" "$url" "$label" || { fail_cleanup; return 1; }
    fi

    log_step "Checking zip integrity..."
    if ! unzip -tq "$zip_path" > /dev/null 2>&1; then
        log_error "The zip file is damaged. Try again, or use --force."
        fail_cleanup
        return 1
    fi

    log_step "Extracting..."
    mkdir -p "$WORK_DIR/out"
    if ! unzip -q -o "$zip_path" -d "$WORK_DIR/out"; then
        log_error "Extraction failed"
        fail_cleanup
        return 1
    fi
    if [[ ! -e "$WORK_DIR/out/$top/$marker" ]]; then
        log_error "Unexpected zip layout: $top/$marker not found"
        fail_cleanup
        return 1
    fi

    # Replace the old copy only now that the new one is complete and valid
    rm -rf "$dest"
    mkdir -p "$dest"
    mv "$WORK_DIR/out/$top" "$dest/$top" || {
        log_error "Could not move the files to $dest"
        fail_cleanup
        return 1
    }
    echo "$version" > "$dest/.version"
    chmod -R a+rX "$dest" 2>/dev/null
    [[ -f "$dest/$top/bin/utplsql" ]] && chmod +x "$dest/$top/bin/utplsql"

    fail_cleanup
    log_success "Saved: $dest/$top"
    return 0
}

# ─── Run ──────────────────────────────────────────────────────────────────────
FAILED=0
CORE_OK=false

if download_component "core" "$UTPLSQL_CORE_VERSION" "$UTPLSQL_CORE_URL" \
        "$UTPLSQL_CORE_DIR" "utPLSQL" "source/install_headless.sql" "utPLSQL.zip"; then
    CORE_OK=true
else
    FAILED=$(( FAILED + 1 ))
fi
echo ""

if ! $CORE_ONLY; then
    if ! download_component "cli" "$UTPLSQL_CLI_VERSION" "$UTPLSQL_CLI_URL" \
            "$UTPLSQL_CLI_DIR" "utPLSQL-cli" "bin/utplsql" "utPLSQL-cli.zip"; then
        # The framework is useful without the CLI: report it, but only the core decides success
        log_warn "The CLI was not downloaded. The framework still installs; tests can run with ut.run in SQLcl."
    fi
    echo ""
fi

if ! $CORE_OK; then
    log_error "utPLSQL core was not downloaded"
    exit 1
fi

READY_MSG="core ${UTPLSQL_CORE_VERSION}"
if ! $CORE_ONLY && [[ -x "$UTPLSQL_CLI_BIN" ]]; then
    READY_MSG="${READY_MSG}, cli ${UTPLSQL_CLI_VERSION}"
fi
log_success "utPLSQL ready: ${READY_MSG}"
echo ""
log_info "Next step: install the framework into a PDB"
echo -e "  ${CYAN}sandbox install utplsql --pdb <pdb>${NC}"
echo ""
exit 0
