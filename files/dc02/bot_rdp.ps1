# Automated RDP connection bot - credential exposure
if(-not(query session stefan.bauer /server:eu-app01)) {
  Get-Process mstsc -IncludeUserName | Where {$_.UserName -eq "EU\stefan.bauer"}|Stop-Process
  mstsc /v:eu-app01
}
