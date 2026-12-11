#!/usr/bin/env bash

# TODO make compatible with old Bash on macOS

set -euo pipefail

TEST_REPO=https://github.com/aicage-dev/aicage.git
BASE_COMMIT=cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad
HEAD_COMMIT=b467ffc7af135c31b8ae47604c6c10a9b3e46a32

# Sample methods
SAMPLE_SYMBOLS="get_docker_client _prepare_direct_gpg_keys container_project_path"

RGCTL_DISCOVER_CMD='rgctl discover . --full --with-limits max-mem-mb=4096,threads=1'

RGCTL_REVIEW_CMD='rgctl -f json review paths --upstream-depth 2 --downstream-depth 1 --fanout 50 --max-symbols 1000'
RGCTL_REVIEW_CMD="${RGCTL_REVIEW_CMD} --base-ref ${BASE_COMMIT}"
RGCTL_REVIEW_CMD="${RGCTL_REVIEW_CMD} --head-ref ${HEAD_COMMIT}"

TEMP_DIR="$(mktemp -d)"

TEST_REPO_PATH="${TEMP_DIR}/test-repo"
TEST_REPO_OTHER_PATH="${TEMP_DIR}/test-repo.other-path"

# Create target folders for .rgctl folders
mkdir -p \
  "${TEMP_DIR}/head" \
  "${TEMP_DIR}/base" \
  "${TEMP_DIR}/base.other-path"

# Get remote repo
git clone "${TEST_REPO}" "${TEST_REPO_PATH}"
cd "${TEST_REPO_PATH}"
git fetch origin "${BASE_COMMIT}" "${HEAD_COMMIT}"

# create .rgctl folder for head commit at absolute path "${TEST_REPO_PATH}"
git checkout --detach "${HEAD_COMMIT}"
$RGCTL_DISCOVER_CMD
# move .rgctl folder to "${TEMP_DIR}/head"
mv .rgctl "${TEMP_DIR}/head"

# create .rgctl folder for base commit at absolute path "${TEST_REPO_PATH}"
git checkout --detach "${BASE_COMMIT}"
$RGCTL_DISCOVER_CMD
# move .rgctl folder to "${TEMP_DIR}/base"
mv .rgctl "${TEMP_DIR}/base"

# create .rgctl folder for base commit at absolute path "${TEST_REPO_OTHER_PATH}"
cd "${TEMP_DIR}"
mv "${TEST_REPO_PATH}" "${TEST_REPO_OTHER_PATH}"
cd "${TEST_REPO_OTHER_PATH}"
$RGCTL_DISCOVER_CMD
# move .rgctl folder to "${TEMP_DIR}/base.other-path"
mv .rgctl "${TEMP_DIR}/base.other-path"

# Cleanup: delete repo, keep .rgctl folders
rm -rf "${TEST_REPO_OTHER_PATH}"

# Create review JSON for head and base at same absolute paths
cd "${TEMP_DIR}/head"
${RGCTL_REVIEW_CMD} --base-artifact "${TEMP_DIR}/base" \
  > "${TEMP_DIR}/review.same-absolute-paths.json"

# Create review JSON for head and base at different absolute paths
${RGCTL_REVIEW_CMD} --base-artifact "${TEMP_DIR}/base.other-path"
  > "${TEMP_DIR}/review.different-absolute-paths.json"


# TODO below dynamically use items in $SAMPLE_SYMBOLS
# TODO below format for readability and line length 120

echo
echo "Show the sample symbol entries and their base/head locations:"
echo


echo
echo "- for head and base at SAME absolute paths:"
echo
jq '.symbols[] | select(.name == "get_docker_client" or .name == "_prepare_direct_gpg_keys" or .name == "container_project_path") | {stable_key, name, base, head}' \
  "${TEMP_DIR}/review.same-absolute-paths.json" \
  > "${TEMP_DIR}/review.sample-symbols.same-absolute-paths.json"


echo
echo "- for head and base at DIFFERENT absolute paths:"
echo
jq '.symbols[] | select(.name == "get_docker_client" or .name == "_prepare_direct_gpg_keys" or .name == "container_project_path") | {stable_key, name, base, head}' \
  "${TEMP_DIR}/review.same-different-paths.json" \
  > "${TEMP_DIR}/review.sample-symbols.different-absolute-paths.json"

echo
printf "Sample .rgctl folders and the JSON files from review are in:\n%s" ${TEMP_DIR}""
