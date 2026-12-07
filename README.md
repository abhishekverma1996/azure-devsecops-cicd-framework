# azure-devsecops-cicd-framework

> **Reusable DevSecOps CI/CD framework for Terraform on Azure.** Multi-stage
> pipeline gates that every infrastructure change should pass: **validate →
> security-scan → cost-estimation → gated-apply → drift-detection** — as
> reusable GitHub Actions workflows and helper scripts.

[![License: MIT](https://img.shields.io/badge/license-MIT-yellow.svg)](LICENSE)
[![Terraform](https://img.shields.io/badge/terraform-1.9+-844FBA?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Azure](https://img.shields.io/badge/azure-azurerm_4.x-0078D4?logo=microsoftazure&logoColor=white)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)

## Stages

```mermaid
flowchart LR
    PR[Pull Request] --> V[1. validate]
    V --> S[2. security-scan]
    S --> C[3. cost-estimation]
    C --> P[plan comment]
    P --> M[Merge to main]
    M --> A[4. gated-apply]
    A --> D[5. drift-detection hourly]
```

| Stage | Gate | What it does |
|---|---|---|
| 1. validate | `workflows/validate.yml` | `terraform fmt -check` + `terraform validate` |
| 2. security-scan | `workflows/security-scan.yml` | `tflint` + `checkov` (SARIF → Code scanning) |
| 3. cost-estimation | `workflows/cost-estimation.yml` | `terraform plan -json` → `scripts/cost-estimate.py` → PR comment with estimated monthly delta |
| 4. gated-apply | `workflows/apply.yml` | environment-protected `terraform apply` (dev/staging/prod) |
| 5. drift-detection | `workflows/drift-detect.yml` | hourly cron compares state vs live, emails on drift |

## Files

```
.
├── .github/workflows/
│   ├── validate.yml            # PR: fmt + validate
│   ├── security-scan.yml       # PR: tflint + checkov → SARIF
│   ├── cost-estimation.yml     # PR: plan + cost estimate comment
│   ├── apply.yml               # manual: env-protected apply
│   └── drift-detect.yml        # cron: drift → email
├── scripts/
│   ├── cost-estimate.py        # parse terraform plan JSON vs price table
│   ├── security-scan.sh        # tflint + checkov wrapper
│   └── validate.sh             # fmt + validate wrapper
├── .gitignore
├── LICENSE
└── README.md
```

## Cost estimation

`scripts/cost-estimate.py` reads `terraform show -json tfplan` and maps each
resource count to a simple price table (in `scripts/cost-estimate.py`), then
prints an estimated monthly delta:

```
$ terraform show -json tfplan | python3 scripts/cost-estimate.py
estimated monthly delta: +$21.16
  +1 azurerm_linux_virtual_machine (B2s)     $18.00
  +1 azurerm_public_ip (Standard)              $2.16
  +1 azurerm_network_interface                  $0.00
  +1 azurerm_resource_group                      $0.00
  +1 azurerm_virtual_network                     $1.00
```

> Prices are illustrative placeholders — replace with your org's Azure price
> list (or hook into Azure Retail Prices API).

## Security scan

`scripts/security-scan.sh` runs both gates, fails loudly on findings:

```bash
./scripts/security-scan.sh
# -> tflint (best practices)
# -> checkov (misconfiguration) -> SARIF output
```

## Quickstart

```bash
# 1. point workflows at your Terraform root (edit backend key + var-file paths in workflows/)
# 2. add required secrets (Azure OIDC + TF_STATE_* + SMTP_* for drift email)
# 3. open a PR → validate/security/cost run → merge → manual apply
# 4. drift email runs hourly
```

## Author

**Abhishek Verma** — DevOps & SRE (Azure · Kubernetes · Terraform)
