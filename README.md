# Temporary VM setup

Utilities for one-time guest recovery over HTTPS when no remoting is available.

- [archive/dev-bootstrap/](archive/dev-bootstrap/) - original development VM bootstrap scripts and instructions, archived unchanged. Historical commands may refer to old paths; do not replay against an existing guest.
- [repair/net.sh](repair/net.sh) - persistent private IPv4 repair for an existing Ubuntu guest using NetworkManager.

## Repair Ubuntu private networking

Download the script over HTTPS, then execute it as root inside the intended guest, supplying the private adapter MAC and IPv4/prefix from your local network register. It refuses a default-route adapter, mismatched MAC, conflicting address, or unmanaged interface. It does not change the hostname, SSH identity, firewall, WAN or GE MCP. It can start an already-enabled inactive SSH service only if the existing configuration listens exclusively on the recovered address; it never restarts it.

```bash
curl -fsSL https://raw.githubusercontent.com/globql/vm-setup-temp/main/repair/net.sh -o /tmp/ge-net.sh && sudo bash /tmp/ge-net.sh PRIVATE_MAC IPV4/PREFIX
```

NetworkManager must already be installed. If the script stops, report the error to the operator; do not bypass its checks. No reboot is required. Keep credentials, keys, machine-specific addresses and production configuration out of this public repository.
