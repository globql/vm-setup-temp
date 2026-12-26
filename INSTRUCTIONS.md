# Guest setup instructions

Download and review the appropriate script over HTTPS. Run only inside the intended new development guest, never on the host or an existing production VM.

## Ubuntu
Download setup-linux.sh, then run it using sudo from the intended login user. Arguments in order: private adapter MAC, IPv4 address/prefix, host IPv4, hostname. NetworkManager and an attached private adapter are required. Existing WAN is unchanged. SSH is limited to the private address and specified host; record the displayed ED25519 public host fingerprint.

## Windows
Download setup-windows.ps1, then run it as administrator. Parameters: PrivateMac, PrivateIP, Hostname. The script preserves WAN and requires a guest reboot after a hostname change. The host operator separately enrolls an independent credential for PowerShell Direct using the exact VM ID. No WAN WinRM exposure is enabled.

Use the actual values in your private network register. Never put passwords in commands or in this repository. If a check fails, stop and ask the operator.
