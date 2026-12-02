#!/usr/bin/env bash
# Render the documented Learning Paths and homepage proxy example and check
# its rewrite rules. Requires Helm, yq v4 and Node.js; build dependencies first.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
CHART="${1:-${REPO_ROOT}/charts/rhdh}"
DOC="${REPO_ROOT}/charts/rhdh/docs/learning-paths-proxy.md"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

# The documentation's only YAML block is a Helm values file.
awk '/^```yaml$/ { copying=1; next } /^```$/ && copying { exit } copying' "${DOC}" > "${TMP_DIR}/values.yaml"
helm template proxy-example "${CHART}" --namespace synthetic \
  --values "${TMP_DIR}/values.yaml" --show-only templates/app-config-configmap.yaml > "${TMP_DIR}/configmap.yaml"
yq -o=json 'select(.kind == "ConfigMap") | .data."app-config.yaml" | from_yaml' \
  "${TMP_DIR}/configmap.yaml" > "${TMP_DIR}/app-config.json"

node - "${TMP_DIR}/app-config.json" <<'NODE'
const assert = require('node:assert/strict');
const config = require(process.argv[2]);
assert.equal(config.developerHub.proxyPath, '/developer-hub');
const endpoint = config.proxy.endpoints['/developer-hub'];
assert.equal(endpoint.target, 'https://content.example.test');
const rules = Object.entries(endpoint.pathRewrite);
assert.equal(rules.length, 2);
const cases = [
  ['/api/proxy/developer-hub', '/content/homepage.json'],
  ['/api/proxy/developer-hub?view=home', '/content/homepage.json?view=home'],
  ['/api/proxy/developer-hub/learning-paths', '/content/learning-paths.json'],
  ['/api/proxy/developer-hub/learning-paths?view=all', '/content/learning-paths.json?view=all'],
];
// http-proxy-middleware uses the first matching rule. Test both orders and
// require exactly one matching rule for each documented request.
for (const [path, expected] of cases) {
  assert.equal(rules.filter(([pattern]) => new RegExp(pattern).test(path)).length, 1, path);
  for (const ordered of [rules, [...rules].reverse()]) {
    const [pattern, replacement] = ordered.find(([key]) => new RegExp(key).test(path));
    assert.equal(path.replace(new RegExp(pattern), replacement), expected);
  }
}
for (const path of ['/api/proxy/developer-hub/other', '/api/proxy/developer-hub/learning-paths-extra']) {
  assert.equal(rules.some(([pattern]) => new RegExp(pattern).test(path)), false, path);
}
console.log('Learning Paths and homepage proxy example: all assertions passed');
NODE
