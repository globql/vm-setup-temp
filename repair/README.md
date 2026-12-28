# Ubuntu private network recovery

Use only inside the intended existing Ubuntu guest, through its Hyper-V console. NetworkManager and curl must already be available. Obtain the private adapter MAC and IPv4/prefix from the local network register.

## One-line command

```bash
curl -fsSL https://raw.githubusercontent.com/globql/vm-setup-temp/main/repair/net.sh -o /tmp/n.sh && sudo bash /tmp/n.sh PRIVATE_MAC IPV4/PREFIX
```

Replace both uppercase placeholders with the intended guest values. Do not run on the host or a different guest. The script checks the adapter identity, refuses a default-route adapter, and configures only the dedicated persistent private profile. No gateway, DNS, hostname, SSH keys, firewall, WAN, or GE MCP configuration is changed. It may start an already-enabled inactive SSH service only when its existing configuration listens exclusively on the recovered private address.

No reboot is required. If it reports STOP or another failure, report the console output to the operator; do not bypass the checks. The operator verifies strict host-key SSH access afterward. Never commit credentials or machine-specific addresses to this public repository.

## Retry if the MAC address is rejected

If the initial run prints "Invalid MAC address", no network settings were changed. Use the following copy-ready command instead. It prompts for the last two MAC octets (from the local network register) and the IPv4 address with prefix, reads the full MAC directly from the guest, and refuses to proceed if there is not exactly one matching adapter. It downloads a fresh copy of the repair script.

```bash
curl -fsSL https://raw.githubusercontent.com/globql/vm-setup-temp/main/repair/net.sh -o /tmp/n.sh && read -rp "Last two MAC octets (xx:xx): " s && read -rp "Private IPv4/prefix: " cidr && if [[ $s =~ ^[0-9a-fA-F]{2}:[0-9a-fA-F]{2}$ ]]; then mac=$(grep -hi -- "${s}$" /sys/class/net/*/address); if [[ $mac =~ ^([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$ ]]; then sudo bash /tmp/n.sh "$mac" "$cidr"; else echo "STOP: expected exactly one matching adapter"; fi; else echo "STOP: invalid MAC suffix"; fi
```

Enter only the values provided by your operator when prompted. Production identifiers are deliberately omitted from this public repository.

If it stops again, report the error and the output of:

```bash
ip -br link
ip -br -4 address
nmcli device status
```

## Retry without prompts (confirmed private interface)

If the operator has confirmed that the intended private adapter is eth1, use this shorter command instead of the interactive retry. Replace only the final IPV4/PREFIX placeholder with the address supplied by the operator before running. It automatically reads the full adapter MAC; no MAC typing or interactive input is needed. The downloaded script must already exist at /tmp/n.sh.

```bash
sudo bash /tmp/n.sh "$(cat /sys/class/net/eth1/address)" IPV4/PREFIX
```

Only use this when the operator has verified the actual VM and the private adapter. Do not use it for a default-route interface. No reboot is required.

## Exact copy and paste command

For the operator-confirmed guest and private interface eth1 only, run this command. The operator explicitly requested this private address in the public instructions for the one-time recovery. Do not run this command on a different VM.

```bash
sudo bash /tmp/n.sh "$(cat /sys/class/net/eth1/address)" 192.168.231.2/24
```

This uses the previously downloaded script and reads the full MAC directly from the interface. No network input prompts or placeholder replacement are required. Provide the sudo password locally if prompted. No reboot is required.

## Exact SSH service recovery command

Run this only after the private IP recovery succeeds on the confirmed guest and the existing SSH service reports failed or inactive. It prepares the standard ephemeral SSH runtime directory, checks the existing configuration, and starts the existing SSH service only if its sole configured listen address is the recovered private address. It never replaces SSH host keys, modifies SSH configuration, opens WAN listening, or restarts an active service.

```bash
sudo install -d -m 0755 /run/sshd && sudo /usr/sbin/sshd -t && cfg=$(sudo /usr/sbin/sshd -T) && if [ "$(printf '%s\n' "$cfg" | sed -n 's/^listenaddress //p')" = "192.168.231.2:22" ]; then sudo systemctl start ssh.service && systemctl is-active ssh.service || sudo systemctl status ssh.service --no-pager -l; else echo "STOP: unexpected SSH listen configuration"; printf '%s\n' "$cfg" | grep -E '^(listenaddress|allowusers) '; fi
```

If the result is active, notify the operator to verify strict host-key remoting. If it reports STOP or another error, return the displayed output. No reboot is needed.

## SSH diagnosis if the operator still cannot connect

This read-only command prints the current service state, the existing effective listen restrictions, listening ports, and the most recent service log entries. Run inside the same confirmed Ubuntu guest and send the output to the operator. Do not change or reinstall SSH.

```bash
systemctl is-active ssh.service; sudo /usr/sbin/sshd -t; sudo /usr/sbin/sshd -T | grep -E '^(listenaddress|allowusers) '; sudo ss -lnt '( sport = :22 )'; sudo journalctl -b -u ssh.service -n 8 --no-pager
```

If no service log entries are available, notify the operator. No reboot or configuration changes are required.
