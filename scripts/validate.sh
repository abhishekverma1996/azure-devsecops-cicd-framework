#!/usr/bin/env bash
set -euo pipefail

echo "==> terraform fmt"
terraform fmt -check -recursive

echo "==> terraform validate"
terraform init -backend=false -input=false
terraform validate
echo "validate OK"
