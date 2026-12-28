param(
  [Parameter(Mandatory=$true)][ValidatePattern('^([0-9a-fA-F]{2}[:-]){5}[0-9a-fA-F]{2}$')][string]$PrivateMac,
  [Parameter(Mandatory=$true)][ipaddress]$PrivateIP,
  [Parameter(Mandatory=$true)][ValidatePattern('^[a-zA-Z0-9-]{1,15}$')][string]$Hostname,
  [ValidateRange(1,32)][int]$PrefixLength=24
)
$ErrorActionPreference='Stop'
if(!( [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))){throw 'Run PowerShell as Administrator'}
if($PrivateIP.AddressFamily -ne 'InterNetwork'){throw 'IPv4 address required'}
$mac=$PrivateMac.Replace(':','-')
$n=@(Get-NetAdapter|Where-Object MacAddress -eq $mac)
if($n.Count -ne 1){throw 'Expected exactly one private adapter'}
$idx=$n[0].ifIndex
if(Get-NetRoute -InterfaceIndex $idx -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue){throw 'Refusing to modify default-route adapter'}
Set-NetIPInterface -InterfaceIndex $idx -AddressFamily IPv4 -Dhcp Disabled
Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 -ErrorAction SilentlyContinue|Where-Object {$_.IPAddress -ne $PrivateIP.IPAddressToString -or $_.PrefixLength -ne $PrefixLength}|Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
if(!(Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 -ErrorAction SilentlyContinue|Where-Object IPAddress -eq $PrivateIP.IPAddressToString)){
New-NetIPAddress -InterfaceIndex $idx -IPAddress $PrivateIP.IPAddressToString -PrefixLength $PrefixLength
}
Set-DnsClientServerAddress -InterfaceIndex $idx -ResetServerAddresses
if($env:COMPUTERNAME -ine $Hostname){Rename-Computer -NewName $Hostname -Force;Write-Host 'Reboot the guest to apply its new hostname.'}
Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4
Write-Host 'Private network configured. Use PowerShell Direct from Hyper-V host; no WAN WinRM listener was opened.'
