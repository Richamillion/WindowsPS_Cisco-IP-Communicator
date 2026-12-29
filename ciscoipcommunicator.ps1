# WindowsPS_Cisco-IP-Communicator - Copyright (C) 2025 Richamillion (https://github.com/Richamillion)
# Licensed under the GNU General Public License v3.0. Keep this notice when you share or change this file.

# Import Required Modules
Import-Module ActiveDirectory

# Get current user (Get-CimInstance works in Windows PowerShell and PowerShell 7)
$loggedOnUser = (Get-CimInstance -ClassName Win32_ComputerSystem).UserName
if (-not $loggedOnUser) {
    Write-Warning "No logged-on user found. Nothing to do."
    return
}
$currentUser = $loggedOnUser.Split('\')[-1]

# Look up only the current user, instead of downloading every user in AD at each logon
$filterName = $currentUser.Replace("'", "''")  # names like o'brien need the quote doubled
$ciscoUser = Get-ADUser -Filter "SamAccountName -eq '$filterName'" -Properties IPPhone
if (-not $ciscoUser -or -not $ciscoUser.IPPhone) {
    # No IPPhone entry for this user, so there's nothing to configure
    return
}

# The device name must be SEP followed by the 12-character MAC from Call Manager
if ($ciscoUser.IPPhone -notmatch '^SEP[0-9A-Fa-f]{12}$') {
    Write-Warning "IPPhone value '$($ciscoUser.IPPhone)' for $currentUser is not SEP followed by a 12-character MAC. Skipping."
    return
}

$communicatorKey = "HKLM:\SOFTWARE\WOW6432Node\Cisco Systems, Inc.\Communicator"
try {
    # Check/create the Communicator key in WOW6432Node
    if (!(Test-Path $communicatorKey)) {
        New-Item -Path $communicatorKey -Force -ErrorAction Stop | Out-Null
    }

    # Set "Communicator" values in WOW6432Node
    Set-ItemProperty -Path $communicatorKey -Name "AlternateDeviceName" -Value 1 -Type DWord -Force -ErrorAction Stop
    Set-ItemProperty -Path $communicatorKey -Name "AlternateTftp" -Value 1 -Type DWord -Force -ErrorAction Stop
    Set-ItemProperty -Path $communicatorKey -Name "UseDefaultMAC" -Value 0 -Type DWord -Force -ErrorAction Stop
    ### MAC ###
    Set-ItemProperty -Path $communicatorKey -Name "HostName" -Value $ciscoUser.IPPhone -Force -ErrorAction Stop
    ### MAC ###
    Set-ItemProperty -Path $communicatorKey -Name "TftpServer1" -Value 0x0101A8C0 -Type DWord -Force -ErrorAction Stop
    Set-ItemProperty -Path $communicatorKey -Name "TftpServer2" -Value 0x0201A8C0 -Type DWord -Force -ErrorAction Stop
} catch {
    # Writing under HKLM needs admin rights or write access to this key
    Write-Warning "Could not write the Cisco IP Communicator settings for ${currentUser}: $_"
}
