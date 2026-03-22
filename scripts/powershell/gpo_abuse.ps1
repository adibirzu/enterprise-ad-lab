# GPO Abuse - eu.apex.corp
# Creates a GPO and grants edit rights to a non-admin user
Install-WindowsFeature -Name GPMC
$gpo_exist = Get-GPO -Name "EUBranding" -erroraction ignore

if ($gpo_exist) {
    # GPO already exists, skip
} else {
    New-GPO -Name "EUBranding" -comment "EU Office Branding Policy"
    New-GPLink -Name "EUBranding" -Target "DC=eu,DC=apex,DC=corp"

    # Set desktop background color
    Set-GPRegistryValue -Name "EUBranding" -key "HKEY_CURRENT_USER\Control Panel\Colors" -ValueName Background -Type String -Value "50 100 150"
    Set-GPRegistryValue -Name "EUBranding" -key "HKEY_CURRENT_USER\Control Panel\Desktop" -ValueName Wallpaper -Type String -Value ""
    Set-GPRegistryValue -Name "EUBranding" -Key "HKEY_LOCAL_MACHINE\Software\Policies\Microsoft\Windows NT\CurrentVersion\WinLogon" -ValueName SyncForegroundPolicy -Type DWORD -Value 1

    # VULN: Allow elena.rossi to edit GPO settings (GPO abuse path)
    Set-GPPermissions -Name "EUBranding" -PermissionLevel GpoEditDeleteModifySecurity -TargetName "elena.rossi" -TargetType "User"
}
