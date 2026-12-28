#!/usr/bin/env bash
# Repair one existing Ubuntu private Ethernet adapter (NetworkManager).
set -euo pipefail
die() { printf 'STOP: %s\n' "$*" >&2; exit 1; }
[[ $EUID == 0 ]] || die 'Run with sudo.'
[[ $# == 2 ]] || die 'Usage: net.sh PRIVATE_MAC IPV4/PREFIX'
mac=${1,,}
cidr=$2
[[ $mac =~ ^([0-9a-f]{2}:){5}[0-9a-f]{2}$ ]] || die 'Invalid MAC address.'
command -v python3 >/dev/null || die 'Python 3 is required to validate the address.'
private_ip=$(python3 - "$cidr" <<'PY'
import ipaddress, sys
try:
    addr = ipaddress.IPv4Interface(sys.argv[1])
    if addr.ip.is_loopback or addr.ip.is_multicast or addr.ip.is_unspecified or addr.ip.is_link_local or addr.ip in (addr.network.network_address, addr.network.broadcast_address):
        raise ValueError("not a usable private-interface host address")
    print(addr.ip)
except ValueError as exc:
    sys.exit(str(exc))
PY
) || die 'Invalid IPv4 host address/prefix.'
[[ $cidr == */* ]] || die 'Specify the prefix explicitly.'
command -v nmcli >/dev/null || die 'NetworkManager is unavailable; no changes made.'
command -v ip >/dev/null || die 'ip command unavailable.'
matches=()
for f in /sys/class/net/*/address; do
    [[ $(cat "$f") == "$mac" ]] && matches+=("$(basename "$(dirname "$f")")")
done
[[ ${#matches[@]} == 1 ]] || die 'Expected exactly one matching private adapter.'
iface=${matches[0]}
[[ $iface != lo ]] || die 'Refusing loopback.'
[[ -z $(ip -4 route show default dev "$iface") && -z $(ip -6 route show default dev "$iface") ]] || die 'Refusing to touch a default-route adapter.'
state=$(nmcli -g GENERAL.STATE device show "$iface") || die 'Cannot inspect NetworkManager device.'
state_code=${state%% *}
[[ $state_code != 10 && $state_code != 20 ]] || die 'Private adapter is unmanaged or unavailable.'
while read -r addr; do
    [[ -z $addr || $addr == "$cidr" ]] || die "Adapter already has a different IPv4 address: $addr"
done < <(ip -o -4 address show dev "$iface" scope global | awk '{print $4}')
if ip -o -4 address show | awk -v dev="$iface" -v ip="$private_ip" '{split($4,a,"/"); if ($2 != dev && a[1] == ip) found=1} END {exit !found}'; then
    die 'Requested address is already assigned to another interface.'
fi

# This dedicated profile is the only persistent configuration we change.
profile=codex-private-recovery
count=$(nmcli -g NAME connection show | grep -Fxc "$profile" || true)
[[ $count -le 1 ]] || die 'Duplicate recovery profiles; no changes made.'
if [[ $count == 1 ]]; then
    existing_mac=$(nmcli -e no -g 802-3-ethernet.mac-address connection show "$profile")
    existing_iface=$(nmcli -g connection.interface-name connection show "$profile")
    [[ ${existing_mac,,} == "$mac" && $existing_iface == "$iface" ]] || die 'Recovery profile is bound to another adapter.'
else
    nmcli connection add type ethernet con-name "$profile" ifname "$iface" \
        802-3-ethernet.mac-address "$mac" ipv4.method manual ipv4.addresses "$cidr" \
        ipv4.never-default yes ipv6.method disabled connection.autoconnect no
fi
nmcli connection modify "$profile" ipv4.method manual ipv4.addresses "$cidr" \
    ipv4.gateway "" ipv4.dns "" ipv4.never-default yes ipv6.method disabled \
    connection.autoconnect-priority 100
nmcli connection up "$profile"
ip -o -4 address show dev "$iface" | awk -v cidr="$cidr" '$4 == cidr {found=1} END {exit !found}' || die 'Expected address did not activate.'
nmcli connection modify "$profile" connection.autoconnect yes
printf '\nPrivate adapter %s configured persistently:\n' "$iface"
ip -br -4 address show dev "$iface"
nmcli -f connection.id,connection.interface-name,connection.autoconnect,802-3-ethernet.mac-address,ipv4.method,ipv4.addresses,ipv4.never-default connection show "$profile"

# If existing SSH failed at boot because its private address was absent,
# start the already-enabled service only when its configured listen address
# is exactly the recovered IP. Do not install, reconfigure, or restart SSH.
if command -v systemctl >/dev/null && ! systemctl is-active --quiet ssh.service && ! systemctl is-active --quiet ssh.socket; then
    if systemctl is-enabled --quiet ssh.service && [[ -x /usr/sbin/sshd ]]; then
        listeners=$(/usr/sbin/sshd -T 2>/dev/null | sed -n 's/^listenaddress //p') || listeners=''
        if [[ $listeners == "$private_ip:22" ]]; then
            systemctl start ssh.service || printf 'SSH did not start; inspect its existing service.\n' >&2
        else
            printf 'SSH is inactive; existing private-only listen configuration could not be confirmed. No SSH changes made.\n'
        fi
    fi
fi
if command -v systemctl >/dev/null; then
    printf 'SSH service: '; systemctl is-active ssh.service || true
    printf 'SSH socket: '; systemctl is-active ssh.socket || true
fi
printf 'Recovery complete. No hostname, SSH keys, firewall, WAN or GE MCP configuration changed.\n'
