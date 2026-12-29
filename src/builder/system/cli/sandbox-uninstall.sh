# ─── sandbox uninstall ────────────────────────────────────────────────────────
# Sourced by sandbox.sh — handles: sandbox uninstall <resource>
# Variables inherited: ACTION, RESOURCE, PARAMS, logging/color functions
# Uses: sandbox-params.sh for dry-run support
# ─────────────────────────────────────────────────────────────────────────────

case "$RESOURCE" in
    apex)
        _if_dry_run "Uninstalling APEX + ORDS" || {
            log_step "Uninstalling APEX + ORDS..."
            bash /usr/sandbox/app/oracle/apex/uninstall.sh
        }
        ;;

    utplsql)
        # Options: --pdb <p> [--schema <s>] [--yes]
        # The script handles --dry-run itself (SANDBOX_DRY_RUN is exported).
        if [[ " $PARAMS " != *" --pdb "* ]]; then
            log_error "--pdb is required"
            echo ""
            echo "Usage: sandbox uninstall utplsql --pdb <pdb> [--schema <name>] [--yes]"
            echo ""
            echo "Example:"
            echo "  sandbox uninstall utplsql --pdb SANDBOX_PDB"
            echo ""
            exit 1
        fi
        log_step "Uninstalling utPLSQL..."
        bash /usr/sandbox/app/oracle/admin/ddl/uninstall-utplsql.sh $PARAMS
        ;;
esac
