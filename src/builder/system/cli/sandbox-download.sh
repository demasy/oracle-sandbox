# ─── sandbox download ─────────────────────────────────────────────────────────
# Sourced by sandbox.sh — handles: sandbox download <resource>
# Variables inherited: ACTION, RESOURCE, PARAMS, logging/color functions
# ─────────────────────────────────────────────────────────────────────────────

case "$RESOURCE" in
    apex)
        log_step "Downloading APEX + ORDS..."
        bash /usr/sandbox/app/download/download-apex.sh
        ;;
    onnx-model)
        # Options (--model, --list, --force, --yes) are passed straight through.
        # The script handles --dry-run itself (SANDBOX_DRY_RUN is exported).
        log_step "Downloading ONNX embedding model..."
        bash /usr/sandbox/app/download/download-onnx-model.sh $PARAMS
        ;;
    utplsql)
        # Options (--core-only, --force) are passed straight through.
        # The script handles --dry-run itself (SANDBOX_DRY_RUN is exported).
        log_step "Downloading utPLSQL..."
        bash /usr/sandbox/app/download/download-utplsql.sh $PARAMS
        ;;
    *)
        log_error "Unknown resource '${RESOURCE}' for sandbox download"
        echo -e "  ${YELLOW}Valid resources:${NC} apex | onnx-model | utplsql"
        exit 1
        ;;
esac
