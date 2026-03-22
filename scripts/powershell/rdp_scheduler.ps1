# RDP Bot Scheduler - eu.apex.corp
# Creates a scheduled task for automated RDP connections (credential exposure)
$task = '/c powershell c:\setup\bot_rdp.ps1'
$repeat = (New-TimeSpan -Minutes 1)
$taskName = "connect_bot"
$user = "EU\stefan.bauer"
$password = "St3f@n_VPEng!"
$action = New-ScheduledTaskAction -Execute "cmd.exe" -Argument "$task"
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval $repeat
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RunOnlyIfNetworkAvailable -DontStopOnIdleEnd

$taskExists = Get-ScheduledTask | Where-Object {$_.TaskName -like $taskName }
if($taskExists) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
}
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -User $user -Password $password -Settings $settings
