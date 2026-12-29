# ─── sandbox install ──────────────────────────────────────────────────────────
# Sourced by sandbox.sh — handles: sandbox install <resource>
# Variables inherited: ACTION, RESOURCE, PARAMS, logging/color functions
# Dependencies: sandbox-params.sh
# ─────────────────────────────────────────────────────────────────────────────

case "$RESOURCE" in
    apex)
        _if_dry_run "Would run: bash /usr/sandbox/app/oracle/apex/install.sh" && exit 0
        log_step "Installing APEX + ORDS..."
        bash /usr/sandbox/app/oracle/apex/install.sh
        ;;
    
    schema)
        # Parse --name parameter for schema selection
        SCHEMA_NAME=$(_parse_param_value "--name" $PARAMS)
        
        if [ -z "$SCHEMA_NAME" ]; then
            log_error "Schema name is required"
            echo ""
            echo "Usage: sandbox install schema --name <schema>"
            echo ""
            echo "Available schemas:"
            echo "  hr  - Human Resources (7 tables, ~107 employees)"
            echo "  oe  - Order Entry (12 tables, ~319 customers)"
            echo "  pm  - Product Media (2 tables with LOBs, ~288 media)"
            echo "  sh  - Sales History (10+ tables, ~55,500 sales)"
            echo ""
            echo "Example:"
            echo "  sandbox install schema --name hr"
            echo ""
            exit 1
        fi
        
        # Normalize schema name to lowercase
        SCHEMA_NAME=$(echo "$SCHEMA_NAME" | tr '[:upper:]' '[:lower:]')
        
        # Validate and route to appropriate installer
        case "$SCHEMA_NAME" in
            hr)
                _if_dry_run "Would run: bash /usr/sandbox/app/oracle/admin/ddl/install-hr-schema.sh" && exit 0
                bash /usr/sandbox/app/oracle/admin/ddl/install-hr-schema.sh
                ;;
            oe)
                _if_dry_run "Would run: bash /usr/sandbox/app/oracle/admin/ddl/install-oe-schema.sh" && exit 0
                bash /usr/sandbox/app/oracle/admin/ddl/install-oe-schema.sh
                ;;
            pm)
                _if_dry_run "Would run: bash /usr/sandbox/app/oracle/admin/ddl/install-pm-schema.sh" && exit 0
                bash /usr/sandbox/app/oracle/admin/ddl/install-pm-schema.sh
                ;;
            sh)
                _if_dry_run "Would run: bash /usr/sandbox/app/oracle/admin/ddl/install-sh-schema.sh" && exit 0
                bash /usr/sandbox/app/oracle/admin/ddl/install-sh-schema.sh
                ;;
            *)
                log_error "Invalid schema name: $SCHEMA_NAME"
                echo ""
                echo "Available schemas: hr, oe, pm, sh"
                echo ""
                exit 1
                ;;
        esac
        ;;

    onnx-model)
        # Options: --user <u> --pdb <p> [--model <key>] [--name <n>] [--file <f>] [--force]
        # The password is never a flag (every command is written to the audit log):
        # it comes from SANDBOX_ONNX_USER_PASSWORD or a hidden prompt.
        # The script handles --dry-run itself (SANDBOX_DRY_RUN is exported).
        if [[ " $PARAMS " != *" --user "* || " $PARAMS " != *" --pdb "* ]]; then
            log_error "--user and --pdb are required"
            echo ""
            echo "Usage: sandbox install onnx-model --user <user> --pdb <pdb> [--model <key>] [--force]"
            echo ""
            echo "Example:"
            echo "  sandbox install onnx-model --user roketto --pdb ROKETTO_PDB"
            echo ""
            echo "Download the model first with: sandbox download onnx-model"
            echo ""
            exit 1
        fi
        log_step "Installing ONNX embedding model..."
        bash /usr/sandbox/app/oracle/admin/ddl/install-onnx-model.sh $PARAMS
        ;;

    utplsql)
        # Options: --pdb <p> [--schema <s>] [--tablespace <t>] [--ddl-trigger] [--force]
        # The owner password is never a flag (every command is written to the audit log):
        # it comes from SANDBOX_UTPLSQL_PASSWORD, or a random one is used.
        # The script handles --dry-run itself (SANDBOX_DRY_RUN is exported).
        if [[ " $PARAMS " != *" --pdb "* ]]; then
            log_error "--pdb is required"
            echo ""
            echo "Usage: sandbox install utplsql --pdb <pdb> [--schema <name>] [--force]"
            echo ""
            echo "Example:"
            echo "  sandbox install utplsql --pdb SANDBOX_PDB"
            echo ""
            echo "Download it first with: sandbox download utplsql"
            echo ""
            exit 1
        fi
        log_step "Installing utPLSQL..."
        bash /usr/sandbox/app/oracle/admin/ddl/install-utplsql.sh $PARAMS
        ;;
esac
