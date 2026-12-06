#!/usr/bin/env python3
"""Tiny Terraform plan cost estimator.

Reads `terraform show -json tfplan` and estimates a monthly delta using a
simple price table. Replace the table with your Azure price list or hook into
the Azure Retail Prices API in production.
"""
import json
import sys

# Price table: resource type -> (approx USD/month)
PRICE_TABLE = {
    "azurerm_linux_virtual_machine": 18.00,
    "azurerm_windows_virtual_machine": 20.00,
    "azurerm_public_ip": 2.16,
    "azurerm_virtual_network": 1.00,
    "azurerm_resource_group": 0.00,
    "azurerm_network_interface": 0.00,
    "azurerm_postgresql_flexible_server": 25.00,
    "azurerm_linux_web_app": 13.14,
    "azurerm_storage_account": 1.00,
    "azurerm_key_vault": 0.00,
    "azurerm_lb": 0.00,
    "azurerm_bastion_host": 30.00,
}


def main(path):
    with open(path, encoding="utf-8") as fh:
        plan = json.load(fh)
    changes = plan.get("resource_changes", [])
    counted = {}
    for change in changes:
        actions = change.get("change", {}).get("actions", [])
        if "create" not in actions:
            continue
        addr = change.get("address", "")
        rtype = addr.split(".")[0]
        counted[rtype] = counted.get(rtype, 0) + 1

    total = 0.0
    lines = []
    for rtype, count in sorted(counted.items()):
        unit = PRICE_TABLE.get(rtype, 0.0)
        sub = unit * count
        total += sub
        lines.append(f"  +{count} {rtype} ({unit:.2f}/mo)   ${sub:.2f}")
    print("estimated monthly delta: +$%.2f" % total)
    if lines:
        print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
