#!/usr/bin/env bash
set -euo pipefail

echo "==> tflint"
command -v tflint >/dev/null || { echo "tflint missing"; exit 1; }
tflint --init
tflint -f compact

echo "==> checkov"
command -v checkov >/dev/null || { echo "checkov missing"; exit 1; }
checkov -d . --download-external-modules true --output sarif --output-file-path checkov.sarif
echo "security scan OK (SARIF: checkov.sarif)"
