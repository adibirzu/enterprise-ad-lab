# Constrained Delegation - eu.apex.corp
# User-based constrained delegation with protocol transition
Set-ADUser -Identity "elena.rossi" -ServicePrincipalNames @{Add='CIFS/eu-dc01.eu.apex.corp'}
Get-ADUser -Identity "elena.rossi" | Set-ADAccountControl -TrustedToAuthForDelegation $true
Set-ADUser -Identity "elena.rossi" -Add @{'msDS-AllowedToDelegateTo'=@('CIFS/eu-dc01.eu.apex.corp','CIFS/eu-dc01')}

# Computer-based constrained delegation without protocol transition
Set-ADComputer -Identity "eu-app01$" -ServicePrincipalNames @{Add='HTTP/eu-dc01.eu.apex.corp'}
Set-ADComputer -Identity "eu-app01$" -Add @{'msDS-AllowedToDelegateTo'=@('HTTP/eu-dc01.eu.apex.corp','HTTP/eu-dc01')}
