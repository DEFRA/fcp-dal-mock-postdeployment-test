#!/usr/bin/env bash
# Runs the upstream half of the DAL mock's contract tests: each schema the mock deploys is checked
# against KITS, through the deployed mock's proxy, using the contract test scripts and config from
# the mock's repo at the deployed version. Nothing that changes data upstream is sent.
set -o pipefail

baseDir=$(cd "$(dirname "$0")/.." && pwd)
cd "${baseDir}" || exit 1

MOCK_REPO="DEFRA/fcp-dal-upstream-services-mock"
MOCK_DIR="${baseDir}/.mock"
ALLURE_DIR="${baseDir}/allure-results"
# the KITS internal gateway schemas; the others need secrets (KITS external gateway, Hitachi)
SCHEMAS="${CONTRACT_SCHEMAS:-bank authenticate internal-user land notifications organisation person reference-data siti-agri}"

# made first, so a run that stops early still gets a (empty) report
mkdir -p "${ALLURE_DIR}"

# only dev's mock proxies to KITS (the upgrade env)
if [ -z "${MOCK_URL}" ] && [ "${ENVIRONMENT}" != "dev" ]; then
  echo "ERROR: ENVIRONMENT must be dev (got '${ENVIRONMENT}'), or MOCK_URL must be set" 1>&2
  exit 1
fi
MOCK_URL="${MOCK_URL:-https://fcp-dal-upstream-services-mock.${ENVIRONMENT}.cdp-int.defra.cloud}"

# on CDP, calls outside the platform (i.e. to GitHub) must go through the proxy, which also routes
# calls to the platform's own (internal) URLs, so everything uses it, schemathesis included
PROXY="${CDP_HTTPS_PROXY:-${CDP_HTTP_PROXY:-${HTTPS_PROXY:-${HTTP_PROXY}}}}"
if [ -n "${PROXY}" ]; then
  export HTTPS_PROXY="${PROXY}" HTTP_PROXY="${PROXY}"
fi
fetch() {
  curl --silent --show-error --fail --location ${PROXY:+--proxy "${PROXY}"} "$@"
}

# the deployed version (from the mock's health check), unless MOCK_REF picks a tag or branch
if [ -z "${MOCK_REF}" ]; then
  MOCK_REF=$( fetch "${MOCK_URL}/health" | jq -r '.version // empty' ) || {
    echo "ERROR: could not reach ${MOCK_URL}/health" 1>&2
    exit 1
  }
  if [ -z "${MOCK_REF}" ]; then
    echo "ERROR: ${MOCK_URL}/health has no version; set MOCK_REF to the tag or branch to test with" 1>&2
    exit 1
  fi
fi

echo "Downloading the contract tests from ${MOCK_REPO} at ${MOCK_REF}..."
archive=$(mktemp)
fetch "https://codeload.github.com/${MOCK_REPO}/tar.gz/${MOCK_REF}" --output "${archive}" || {
  echo "ERROR: could not download ${MOCK_REPO} at ${MOCK_REF}" 1>&2
  rm -f "${archive}"
  exit 1
}
rm -rf "${MOCK_DIR}"
mkdir -p "${MOCK_DIR}"
tar --extract --gzip --strip-components=1 --file "${archive}" --directory "${MOCK_DIR}"
rm -f "${archive}"

failed=()
for schema in ${SCHEMAS}; do
  echo
  echo "==== Checking the ${schema} schema against KITS ===="
  CONTRACT_RUNNER=local \
    CONTRACT_READ_ONLY=true \
    CONTRACT_ALLURE_DIR="${ALLURE_DIR}" \
    KITS_INTERNAL_URL="${KITS_INTERNAL_URL:-${MOCK_URL}/proxy/internal/extapi}" \
    "${MOCK_DIR}/test/contract/check-schema.sh" "${schema}" || failed+=("${schema}")
done

echo
if [ ${#failed[@]} -gt 0 ]; then
  echo "❌ Contract tests failed for: ${failed[*]}"
  exit 1
fi
echo "✅ All contract tests passed"
