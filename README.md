# terraform-drift-pipeline

> **Terraform drift detection & alerting pipeline** — a reusable CI/CD
> workflow that compares the remote Terraform state against live Azure
> infrastructure and **emails the ops team** when drift is detected.

[![License: MIT](https://img.shields.io/badge/license-MIT-yellow.svg)](LICENSE)

## What is drift?

When infrastructure is changed **outside Terraform** (e.g. someone edits a
resource in the Azure portal, or a manual script tweaks a firewall rule), the
live cloud diverges from the state Terraform thinks exists. The next
`terraform plan` then shows changes nobody asked for — and an unguarded
`apply` could clobber the manual fix. This is **configuration drift**.

## What this pipeline does

| Aspect | Behaviour |
|---|---|
| Trigger | Daily `06:00 UTC` (cron) + manual `workflow_dispatch` |
| Matrix | Checks `dev`, `staging`, `prod` independently |
| Detection | `terraform plan -detailed-exitcode` — `0` = in sync, `2` = drift |
| Report | Summarises add/change/delete with a diff of affected resources |
| Alert | Sends an email (SMTP) with the drift summary attached |

This repo is **a pipeline, not an infra repo** — it points at any Terraform
root module via `workflow_dispatch` (or your own default) and the same backend
keys you already use.

## How it works

```
GitHub Actions (cron / manual)
   │  OIDC login to Azure (no secrets in repo)
   ▼
terraform init (remote state, per-env key)
   ▼
terraform plan -detailed-exitcode -var-file=environments/<env>.tfvars
   │
   ├─ exit 0 → in sync → no email, done
   ├─ exit 1 → plan errored → check logs
   └─ exit 2 → DRIFT → generate summary → send SMTP email
```

## Files

```
.
├── .github/workflows/
│   └── drift-detect.yml      # the pipeline (matrix, drift, email)
├── scripts/
│   └── drift-check-local.sh  # same check without GitHub Actions
├── README.md
└── LICENSE
```

## Setup (required secrets)

Add to **Settings → Secrets and variables → Actions**:

```
# Azure OIDC (same as your other Terraform repos)
AZURE_CLIENT_ID
AZURE_TENANT_ID
AZURE_SUBSCRIPTION_ID
TF_STATE_STORAGE_ACCOUNT
TF_STATE_CONTAINER
TF_STATE_ACCESS_KEY

# SMTP email
SMTP_HOST          e.g. smtp.gmail.com
SMTP_PORT          e.g. 587
SMTP_USERNAME      your smtp user
SMTP_PASSWORD      your smtp app password
MAIL_TO            ops@example.com
MAIL_FROM          cicd@example.com
```

> The `backend` key and `environments/<env>.tfvars` path must match the infra
> repo you point this at. Adjust in `drift-detect.yml` if your infra repo uses
> a different layout.

## Local alternative

```bash
# from the infra repo root, with TF_STATE_* exported:
./scripts/drift-check-local.sh dev
```

Writes `drift-report.md` and emails via SMTP env vars (or `mailx` if
configured).

## Extending (roadmap)

- **Slack/Teams webhook** alongside email (same `if: exit_code == '2'` gate).
- **Cooldown** — at most one email per env per week (avoid alert fatigue).
- **Drift trend** — append per-run summaries to a tracked history file.
- **Auto-reconciliation PR** — open a PR containing the drift diff for a human
  to review and apply.

## Author

**Abhishek Verma** — DevOps & SRE (Azure · Kubernetes · Terraform)
