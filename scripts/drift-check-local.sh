#!/usr/bin/env bash
# Local drift check for a Terraform root module (no GitHub Actions required).
#
# Usage:
#   ./scripts/drift-check-local.sh <environment>   # e.g. dev
#
# Requirements: terraform CLI, az login performed, remote state secrets exported
#   (TF_STATE_STORAGE_ACCOUNT, TF_STATE_CONTAINER, TF_STATE_ACCESS_KEY).
#
# Prints a drift summary and (optionally) emails it. Emailing requires one of:
#   - `mailx`/`sendmail` configured (uses $MAIL_TO), or
#   - SMTP env vars: SMTP_HOST, SMTP_PORT, SMTP_USERNAME, SMTP_PASSWORD,
#     MAIL_FROM, MAIL_TO (uses a tiny Python SMTP client below).
set -euo pipefail

ENV="${1:?usage: drift-check-local.sh <environment>}"
VAR_FILE="environments/${ENV}.tfvars"
STATE_KEY="vm-lb-bastion-${ENV}.tfstate"

echo "==> init (remote state, ${ENV})"
terraform init \
  -backend-config="storage_account_name=${TF_STATE_STORAGE_ACCOUNT}" \
  -backend-config="container_name=${TF_STATE_CONTAINER}" \
  -backend-config="key=${STATE_KEY}" \
  -backend-config="access_key=${TF_STATE_ACCESS_KEY}" >/dev/null

echo "==> plan (drift check)"
set +e
terraform plan -detailed-exitcode -no-color -var-file="${VAR_FILE}" -out=tfplan > plan.log 2>&1
code=$?
set -e
cat plan.log

if [ "${code}" -eq 0 ]; then
  echo "==> NO DRIFT (in sync)"
  exit 0
fi
if [ "${code}" -eq 1 ]; then
  echo "==> terraform plan ERRORED (exit 1) — check plan.log"
  exit 1
fi

echo "==> DRIFT DETECTED (exit 2)"
{
  echo "## Drift detected in \`${ENV}\`"
  echo
  echo "Changes Terraform wants to make:"
  echo
  terraform show -json tfplan | python3 -c '
import json, sys
p = json.load(sys.stdin)
chg = p.get("resource_changes", [])
new  = [c for c in chg if "create" in c["change"]["actions"]]
mod  = [c for c in chg if "update" in c["change"]["actions"]]
rmv  = [c for c in chg if "delete" in c["change"]["actions"]]
print(f"- resources to ADD:    {len(new)}")
print(f"- resources to CHANGE: {len(mod)}")
print(f"- resources to DELETE: {len(rmv)}")
print()
for c in mod[:25]:
    print(f"- `{c[\"address\"]}` -> {c[\"change\"][\"actions\"]}")
'
} > drift-report.md

echo "==> report: drift-report.md"
cat drift-report.md

if [ -n "${SMTP_HOST:-}" ]; then
  echo "==> sending email via SMTP"
  python3 - <<'PY'
import os, smtplib
from email.message import EmailMessage

msg = EmailMessage()
msg["Subject"] = f"[Drift] {os.environ['ENV']} Terraform infrastructure drifted"
msg["From"] = os.environ["MAIL_FROM"]
msg["To"] = os.environ["MAIL_TO"]
msg.set_content(open("drift-report.md", encoding="utf-8").read())

with smtplib.SMTP(os.environ["SMTP_HOST"], int(os.environ["SMTP_PORT"])) as s:
    s.starttls()
    s.login(os.environ["SMTP_USERNAME"], os.environ["SMTP_PASSWORD"])
    s.send_message(msg)
print("email sent")
PY
elif command -v mailx >/dev/null 2>&1; then
  echo "==> sending email via mailx"
  mailx -s "[Drift] ${ENV} Terraform drifted" "${MAIL_TO:?MAIL_TO required}" < drift-report.md
  echo "email sent"
else
  echo "!! no SMTP env or mailx found — skipping email (report saved to drift-report.md)"
fi

echo "==> done (drift found)"
exit 2
