#!/bin/bash
# ============================================
# ONNX model registry (shared library)
# ============================================
# Source this file; it only defines data and helpers.
#   source /usr/sandbox/app/download/onnx-models.sh
#
# Used by:
#   download-onnx-model.sh   (sandbox download onnx-model)
#   install-onnx-model.sh    (sandbox install onnx-model)
#
# Source of the links and numbers:
#   https://docs.oracle.com/en/database/oracle/oracle-database/26/vecse/import-pretrained-models-onnx-format-vector-generation-database.html
#
# The links are pre-authenticated Oracle Object Storage URLs and may expire.
# Override any of them with SANDBOX_SRC_ORACLE_ONNX_MODEL_<FILE_ID>, for example
#   SANDBOX_SRC_ORACLE_ONNX_MODEL_E5_SMALL=https://...
# ============================================

ONNX_MODEL_DIR="${SANDBOX_ONNX_MODEL_DIR:-/opt/oracle/models}"
ONNX_DEFAULT_KEY="${SANDBOX_ONNX_DEFAULT_MODEL:-e5-small}"

# Keys users type after --model, in display order
ONNX_KEYS="e5-small e5-base minilm clip"

# key -> file ids (a key can have more than one file, e.g. the CLIP pair)
declare -A ONNX_KEY_FILES=(
    [e5-small]="e5_small"
    [e5-base]="e5_base"
    [minilm]="minilm"
    [clip]="clip_txt clip_img"
)

# file id -> .onnx file name (what the database loads)
declare -A ONNX_FILE_NAME=(
    [e5_small]="multilingual_e5_small.onnx"
    [e5_base]="multilingual_e5_base.onnx"
    [minilm]="all_MiniLM_L12_v2.onnx"
    [clip_txt]="clip_vit_base_patch32_txt.onnx"
    [clip_img]="clip_vit_base_patch32_img.onnx"
)

# file id -> zip name on Oracle Object Storage
declare -A ONNX_FILE_ZIP=(
    [e5_small]="multilingual_e5_small_augmented.zip"
    [e5_base]="multilingual_e5_base_augmented.zip"
    [minilm]="all_MiniLM_L12_v2_augmented.zip"
    [clip_txt]="clip_vit_base_patch32_txt_augmented.zip"
    [clip_img]="clip_vit_base_patch32_img_augmented.zip"
)

# file id -> default download URL (from Oracle's docs page)
declare -A ONNX_FILE_URL=(
    [e5_small]="https://adwc4pm.objectstorage.us-ashburn-1.oci.customer-oci.com/p/3ZkNN9ORHrCvTFBx5wXh_UnWT5SkudyzqzOFWkEwcDW32yRA1ZbOF-qeG-KQK7ba/n/adwc4pm/b/OML-ai-models/o/multilingual_e5_small_augmented.zip"
    [e5_base]="https://objectstorage.us-ashburn-1.oraclecloud.com/p/SixA8FrMqul15N-qFEm5EsxusdyVzxEarw_GVAoNesn13VFy0EtdEsGUhtU0i8S8/n/adwc4pm/b/OML-ai-models/o/multilingual_e5_base_augmented.zip"
    [minilm]="https://adwc4pm.objectstorage.us-ashburn-1.oci.customer-oci.com/p/TtH6hL2y25EypZ0-rrczRZ1aXp7v1ONbRBfCiT-BDBN8WLKQ3lgyW6RxCfIFLdA6/n/adwc4pm/b/OML-ai-models/o/all_MiniLM_L12_v2_augmented.zip"
    [clip_txt]="https://adwc4pm.objectstorage.us-ashburn-1.oci.customer-oci.com/p/uOaue-BqfWh1z2jwYTJcT0k4H-rihCW0kMbkcHsK0PrHC9MFKhqfSr88n3SSQXsB/n/adwc4pm/b/OML-ai-models/o/clip_vit_base_patch32_txt_augmented.zip"
    [clip_img]="https://adwc4pm.objectstorage.us-ashburn-1.oci.customer-oci.com/p/FiHMIQJ8esEufIbv96CpoE2dzlZHZhn0g6Nx63LYAHELKUUB-2GUumRgVkzT-DmV/n/adwc4pm/b/OML-ai-models/o/clip_vit_base_patch32_img_augmented.zip"
)

# file id -> zip size in MB, as listed by Oracle (used for disk and sanity checks)
declare -A ONNX_FILE_SIZE_MB=(
    [e5_small]=77
    [e5_base]=1040
    [minilm]=117
    [clip_txt]=244
    [clip_img]=335
)

# file id -> vector dimensions
declare -A ONNX_FILE_DIMS=(
    [e5_small]=384
    [e5_base]=768
    [minilm]=384
    [clip_txt]=512
    [clip_img]=512
)

# file id -> default model name inside the database
# (E5_MULTI is kept for e5-small so existing tables and queries keep working)
declare -A ONNX_FILE_DBNAME=(
    [e5_small]="E5_MULTI"
    [e5_base]="E5_BASE"
    [minilm]="ALL_MINILM"
    [clip_txt]="CLIP_TXT"
    [clip_img]="CLIP_IMG"
)

# key -> languages (for --list)
declare -A ONNX_KEY_LANGS=(
    [e5-small]="multilingual (about 100 languages)"
    [e5-base]="multilingual (about 100 languages)"
    [minilm]="English"
    [clip]="text + image pair"
)

# Is this a known --model key?
onnx_key_valid() {
    local k
    for k in $ONNX_KEYS; do
        [[ "$k" == "$1" ]] && return 0
    done
    return 1
}

# URL for a file id; an override from the environment wins over the built-in link
onnx_file_url() {
    local id="$1"
    local var="SANDBOX_SRC_ORACLE_ONNX_MODEL_${id^^}"
    local override="${!var:-}"
    if [[ -n "$override" ]]; then
        echo "$override"
    else
        echo "${ONNX_FILE_URL[$id]}"
    fi
}
