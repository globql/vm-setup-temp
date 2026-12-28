#!/usr/bin/env bash
set -euo pipefail
[[ $(id -u) == 0 ]] || { echo 'Run using sudo'; exit 1; }
[[ $# == 4 ]] || { echo 'Usage: setup-linux.sh PRIVATE_MAC PRIVATE_IP/PREFIX HOST_IP HOSTNAME'; exit 2; }
mac=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
cidr="$2"; hostip="$3"; name="$4"; ip=$(printf '%s' "$cidr" | cut -d/ -f1)
[[ "$mac" =~ ^([0-9a-f]{2}:){5}[0-9a-f]{2}$ && "$cidr" =~ ^[0-9.]+/[0-9]+$ && "$hostip" =~ ^[0-9.]+$ && "$name" =~ ^[a-zA-Z0-9-]+$ ]] || { echo 'Invalid argument'; exit 2; }
command -v nmcli >/dev/null || { echo 'NetworkManager required; stop and ask operator'; exit 1; }
iface=''
for f in /sys/class/net/*/address; do if [[ $(cat "$f") == "$mac" ]]; then iface=$(basename "$(dirname "$f")"); break; fi; done
[[ -n "$iface" ]] || { echo 'Private adapter not found'; exit 1; }
if ip route show default | grep -Eq "dev $iface( |$)"; then echo 'Refusing to modify default-route interface'; exit 1; fi
user=$(printenv SUDO_USER || true)
[[ "$user" =~ ^[a-zA-Z0-9_-]+$ && "$user" != root ]] || { echo 'Invoke sudo from intended guest login user'; exit 1; }
hostnamectl set-hostname "$name"
profile=codex-dev-private
if nmcli -t -f NAME connection show | grep -Fxq "$profile"; then
  nmcli connection modify "$profile" connection.interface-name "$iface" 802-3-ethernet.mac-address "$mac" ipv4.method manual ipv4.addresses "$cidr" ipv4.gateway "" ipv4.dns "" ipv4.never-default yes ipv6.method disabled connection.autoconnect yes connection.autoconnect-priority 100
else
  nmcli connection add type ethernet con-name "$profile" ifname "$iface" 802-3-ethernet.mac-address "$mac" ipv4.method manual ipv4.addresses "$cidr" ipv4.never-default yes ipv6.method disabled connection.autoconnect yes connection.autoconnect-priority 100
fi
nmcli connection up "$profile"
ip -br -4 addr show dev "$iface"
systemctl stop ssh.socket ssh.service 2>/dev/null || true
install -d -m 755 /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/90-dev-private.conf <<EOF
AddressFamily inet
ListenAddress $ip
AllowUsers $user@$hostip
PermitRootLogin no
DisableForwarding yes
X11Forwarding no
EOF
chmod 600 /etc/ssh/sshd_config.d/90-dev-private.conf
if ! command -v /usr/sbin/sshd >/dev/null; then apt-get update; apt-get install -y openssh-server; fi
if systemctl list-unit-files ssh.socket | grep -q '^ssh.socket'; then systemctl disable --now ssh.socket; fi
systemctl stop ssh.service
if [[ ! -e /var/lib/dev-ssh-identity-created ]]; then
  backup=$(mktemp -d /root/dev-ssh-host-keys.XXXXXX)
  for key in /etc/ssh/ssh_host_*; do if [[ -e "$key" ]]; then mv "$key" "$backup/"; fi; done
  ssh-keygen -A
  touch /var/lib/dev-ssh-identity-created
fi
mkdir -p /run/sshd
/usr/sbin/sshd -t
effective=$(/usr/sbin/sshd -T | sed -n 's/^listenaddress //p')
[[ "$effective" == "$ip:22" ]] || { echo 'Additional inherited SSH listeners; stop and ask operator'; exit 1; }
systemctl enable ssh.service
systemctl restart ssh.service
ss -lnt '( sport = :22 )'
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
echo "SSH ready for $user@$ip from $hostip"