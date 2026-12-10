#!/usr/bin/env bash
# Gera ansible/inventory/hosts.ini a partir das VMs do resource group.
# Uso: ./scripts/gen-inventory.sh   (requer `az login` feito)
#      AZURE_RG=lab-rg ./scripts/gen-inventory.sh
set -euo pipefail

LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${LAB_DIR}/ansible/inventory/hosts.ini"
RG="${AZURE_RG:-lab-rg}"
PREFIX="${PROJECT:-lab}-"

command -v az >/dev/null || { echo "Azure CLI não encontrado"; exit 1; }

az vm list -g "$RG" -d --query '[].{Name:name, Power:powerState, Priv:privateIps, Pub:publicIps, OS:storageProfile.osDisk.osType}' -o json \
| PREFIX="$PREFIX" python3 -c '
import json, os, sys
prefix = os.environ["PREFIX"]

def group(name):
    if name.startswith("srv-"): return "linux_servers"
    if name.startswith("db-"):  return "databases"
    if name.startswith("mon-"): return "monitoring"
    if name.startswith("win-"): return "windows_servers"
    return None

for vm in json.load(sys.stdin):
    if vm.get("Power") != "VM running":
        continue
    name = vm["Name"]
    short = name[len(prefix):] if name.startswith(prefix) else name
    grp = group(short)
    ips = vm.get("Pub") or vm.get("Priv") or []
    if not grp or not ips:
        continue
    user = "labadmin"
    print(f"{grp}|{short}|{ips[0]}|{user}|{vm[\"Name\"]}")
' > /tmp/azure-vms.$$

{
  echo "# Gerado por gen-inventory.sh em $(date -Is) — RG $RG"
  echo ""
  for grp in linux_servers databases monitoring windows_servers; do
    echo "[$grp]"
    grep "^$grp|" /tmp/azure-vms.$$ | while IFS='|' read -r _ h ip user name; do
      echo "$h ansible_host=$ip ansible_user=$user # $name"
    done
    echo ""
  done
  echo "[all:vars]"
  echo "ansible_ssh_private_key_file=~/.ssh/id_ed25519"
  echo "ansible_become=true"
  echo "ansible_become_method=sudo"
} > "$OUT"

rm -f /tmp/azure-vms.$$
echo "hosts.ini gerado em $OUT"
cat "$OUT"
