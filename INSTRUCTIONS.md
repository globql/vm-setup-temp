# Guest setup instructions

Download and review the appropriate script over HTTPS. Run only inside the intended new development guest, never on the host or an existing production VM.

## Ubuntu
Download setup-linux.sh, then run it using sudo from the intended login user. Arguments in order: private adapter MAC, IPv4 address/prefix, host IPv4, hostname. NetworkManager and an attached private adapter are required. Existing WAN is unchanged. SSH is limited to the private address and specified host; record the displayed ED25519 public host fingerprint.

## Windows
Download setup-windows.ps1, then run it as administrator. Parameters: PrivateMac, PrivateIP, Hostname. The script preserves WAN and requires a guest reboot after a hostname change. The host operator separately enrolls an independent credential for PowerShell Direct using the exact VM ID. No WAN WinRM exposure is enabled.

Use the actual values in your private network register. Never put passwords in commands or in this repository. If a check fails, stop and ask the operator.

## Copy and paste — development VM setup

Run in Ubuntu Dev Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/globql/vm-setup-temp/main/setup-linux.sh -o /tmp/setup.sh && sudo bash /tmp/setup.sh 00:15:5d:00:a0:c3 192.168.231.5/24 192.168.231.1 codex-linux-dev
```

Run in Windows Dev PowerShell as Administrator:

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/globql/vm-setup-temp/main/setup-windows.ps1 -OutFile "$env:TEMP\setup.ps1" -ErrorAction Stop; Unblock-File "$env:TEMP\setup.ps1"; & "$env:TEMP\setup.ps1" -PrivateMac "00-15-5D-00-A0-C5" -PrivateIP "192.168.231.6" -Hostname "CODEX-WIN-DEV"
```

Reboot Windows Dev after its hostname change. Return the Ubuntu SSH public host fingerprint and Windows network result to the operator. Do not share passwords.
