#!/usr/bin/env bash
# Gera ansible/inventory/hosts.ini a partir dos IPs das VMs no Azure.
# Uso: ./scripts/gen-inventory.sh   (requer `az login` feito)
set -euo pipefail

LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${LAB_DIR}/ansible/inventory/hosts.ini"
RG="${AZURE_RG:-lab-rg}"
LOCATION="${AZURE_LOCATION:-brazilsouth}"

command -v az >/dev/null || { echo "Azure CLI não encontrado"; exit 1; }

echo "# Gerado por gen-inventory.sh em $(date -Is) — RG $RG" > "$OUT"
echo "" >> "$OUT"

az vm list -g "$RG" -d \
  --query '[].{Name:name, Priv:privateIps, Pub:publicIps}' -o json | python3 -c '
import json, sys
for vm in json.load(sys.stdin):
    short = vm["Name"].split("-")[-1]
    ips = vm.get("Pub") or vm.get("Priv") or []
    if ips:
        os = "windows" if "win-" in vm["Name"] else "linux"
        user = "labadmin" if os == "linux" else "labadmin"
        print(f"{short} ansible_host={ips[0]} ansible_user={user} # {vm[\"Name\"]}")
' >> "$OUT"

echo "hosts.ini gerado em $OUT"
cat "$OUT"
