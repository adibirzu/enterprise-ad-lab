# AS-REP Roasting - eu.apex.corp
# Disable Kerberos pre-authentication for targeted accounts
Get-ADUser -Identity "hans.mueller" | Set-ADAccountControl -DoesNotRequirePreAuth:$true
Get-ADUser -Identity "carlos.ruiz" | Set-ADAccountControl -DoesNotRequirePreAuth:$true
