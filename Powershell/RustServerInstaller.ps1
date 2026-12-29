# Rust Server Installer (Powershell Edition) (v4.0.0) by lilciv

$CurlOpts = @('-fSL', '--connect-timeout', '30', '--speed-limit', '1', '--speed-time', '60')
$MaxAttempts = 3
$SteamCMDURL = "https://client-update.steamstatic.com/installer/steamcmd.zip"
$OxideReleaseURL = "https://github.com/OxideMod/Oxide.Rust/releases/latest/download/Oxide.Rust.zip"
$OxideStagingURL = "https://downloads.oxidemod.com/artifacts/Oxide.Rust/staging/Oxide.Rust.zip"
$CarbonReleaseURL = "https://github.com/CarbonCommunity/Carbon.Core/releases/download/production_build/Carbon.Windows.Release.zip"
$CarbonStagingURL = "https://github.com/CarbonCommunity/Carbon/releases/download/staging_build/Carbon.Windows.Debug.zip"
$RustEditURL = "https://github.com/k1lly0u/Oxide.Ext.RustEdit/raw/master/Oxide.Ext.RustEdit.dll"
$DefaultMapURL = "https://www.dropbox.com/s/ig1ds1m3q5hnflj/proc_install_1.0.map?dl=1"

$ProgressPreference = 'SilentlyContinue'

#----------------------------------------------
# Functions
#----------------------------------------------

function Set-Title([string]$Title) {
    $host.UI.RawUI.WindowTitle = $Title
}

function Show-Banner([string]$Text) {
    Clear-Host
    Write-Host $Text
    Write-Host "------------------------------"
}

function Stop-Setup([string]$Reason) {
    Set-Title "Setup Failed"
    Write-Host ""
    Write-Host "ERROR: $Reason"
    Write-Host ""
    Pause
    exit 1
}

function Read-Value([string]$Prompt, [string]$Default) {
    $Value = Read-Host $Prompt
    Write-Host ""
    if ([string]::IsNullOrEmpty($Value)) { return $Default }
    return $Value
}

function Read-Number([string]$Prompt, [string]$Default) {
    while ($true) {
        $Value = Read-Value $Prompt $Default
        if ($Value -match '^[0-9]+$') { return $Value }
        Write-Host "Please enter numbers only."
    }
}

function Read-YesNo([string]$Prompt) {
    do {
        $Answer = Read-Host "$Prompt [Y/N]"
    } until ($Answer -match '^[YN]')
    return ($Answer -match '^Y')
}

function Read-Menu([string]$Prompt) {
    $Answer = Read-Host $Prompt
    Clear-Host
    if ([string]::IsNullOrEmpty($Answer)) { return "" }
    return $Answer.Substring(0, 1)
}

function Enter-Folder([string]$Path) {
    try {
        if (!(Test-Path -LiteralPath $Path -PathType Container)) {
            New-Item -Path $Path -ItemType Directory -ErrorAction Stop | Out-Null
        }
        Set-Location -LiteralPath $Path -ErrorAction Stop
        return $true
    }
    catch {
        Write-Host "Could not create or open `"$Path`". Please check the path and try again."
        Write-Host ""
        return $false
    }
}

function Get-NextAttempt([string]$Message, [int]$Attempt) {
    Write-Host ""
    Write-Host "$Message Attempt $Attempt of $MaxAttempts."
    if ($Attempt -ge $MaxAttempts) {
        if (!(Read-YesNo "Do you want to try again?")) { return 0 }
        $Attempt = 0
    }
    Write-Host "Trying again in 5 seconds..."
    Start-Sleep -Seconds 5
    return ($Attempt + 1)
}

function Get-Download([string]$Name, [string]$URL, [string]$OutFile, [switch]$Unzip) {
    $Attempt = 1
    while ($Attempt -gt 0) {
        if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
        try {
            curl.exe @CurlOpts $URL --output $OutFile
            if (($LASTEXITCODE -eq 0) -and (Test-Path -LiteralPath $OutFile)) {
                if ($Unzip) {
                    Expand-Archive -LiteralPath $OutFile -DestinationPath ./ -Force -ErrorAction Stop
                    Remove-Item -LiteralPath $OutFile -Force
                }
                return $true
            }
        }
        catch {
            Write-Host $_.Exception.Message
        }
        if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
        $Attempt = Get-NextAttempt "$Name download or install failed." $Attempt
    }
    return $false
}

function Save-File([string]$Path, [string[]]$Content) {
    try {
        Set-Content -LiteralPath $Path -Value (($Content -join "`n") -split "`r?`n") -Encoding Oem -ErrorAction Stop
    }
    catch {
        Stop-Setup "$(Split-Path $Path -Leaf) could not be created. Check that you have permission to write to $ForceInstall"
    }
}

#----------------------------------------------
# Intro
#----------------------------------------------

Set-Title "Rust Server Installer - lilciv"
Write-Host "This script will install a Rust Server on your computer."
Write-Host ""
Pause
Clear-Host

if ($PSVersionTable.PSVersion.Major -lt 5) {
    Stop-Setup "This script needs PowerShell 5 or newer. Please use the edition for older operating systems instead."
}
if (!(Get-Command curl.exe -ErrorAction SilentlyContinue)) {
    Stop-Setup "curl was not found. This script needs Windows 10 (1803) or newer."
}

#----------------------------------------------
# SteamCMD
#----------------------------------------------

Set-Title "Installing SteamCMD..."
do {
    Write-Host "Enter the location you want SteamCMD installed (Default: C:\SteamCMD)"
    Write-Host ""
    $SteamCMD = (Read-Value "Location" "C:\SteamCMD").Replace('"', '')
} until (Enter-Folder $SteamCMD)

if (!(Get-Download "SteamCMD" $SteamCMDURL "SteamCMD.zip" -Unzip)) {
    Stop-Setup "SteamCMD could not be installed, so setup cannot continue."
}
Show-Banner "SteamCMD installed!"

#----------------------------------------------
# Server Branch
#----------------------------------------------

Set-Title "Setting Up Your Server"
$Choice = ""
while ($Choice -notin '1', '2') {
    Write-Host ""
    Write-Host "Pick Your Server Branch"
    Write-Host ""
    Write-Host "1: Main Branch Server"
    Write-Host "2: Staging Branch Server"
    Write-Host ""
    $Choice = Read-Menu "Enter 1 or 2"
    if ($Choice -notin '1', '2') { Write-Host "Please Enter 1 or 2." }
}

if ($Choice -eq '1') {
    $Branch = "release"
    $RustName = "Rust"
    $AppUpdate = @('258550')
    $DefaultDir = "C:\RustServer"
}
else {
    $Branch = "staging"
    $RustName = "Rust Staging"
    $AppUpdate = @('258550', '-beta', 'staging')
    $DefaultDir = "C:\RustStagingServer"
}

#----------------------------------------------
# Rust Server Install
#----------------------------------------------

do {
    Write-Host "WARNING: Be sure there is not an existing Rust Server installation in this directory."
    Write-Host "The folder should either be empty or non-existent."
    Write-Host ""
    Write-Host "Enter the location you want the $RustName Server installed (Default: $DefaultDir)"
    Write-Host ""
    $ForceInstall = (Read-Value "Location" $DefaultDir).Replace('"', '')
} until (Enter-Folder $ForceInstall)

Set-Title "Installing $RustName Server..."
$Manifest = "$ForceInstall\steamapps\appmanifest_258550.acf"
$Attempt = 1
while ($true) {
    & "$SteamCMD\steamcmd.exe" +force_install_dir $ForceInstall +login anonymous +app_update @AppUpdate +quit
    $SteamExit = $LASTEXITCODE
    if (Test-Path -LiteralPath "$ForceInstall\RustDedicated.exe") {
        if ($SteamExit -eq 0) { break }
        # Check if Steam reports the server as fully installed
        if ((Test-Path -LiteralPath $Manifest) -and (Select-String -LiteralPath $Manifest -Pattern '"StateFlags"\s+"4"' -Quiet)) { break }
    }
    $Attempt = Get-NextAttempt "$RustName Server download failed. Check your internet connection and free disk space." $Attempt
    if ($Attempt -eq 0) {
        Stop-Setup "$RustName Server could not be installed, so setup cannot continue."
    }
}
Show-Banner "$RustName Server Installed!"

#----------------------------------------------
# Framework Choice
#----------------------------------------------

Set-Title "Setting Up Your Server"
$Choice = ""
while ($Choice -notin '1', '2', '3') {
    Write-Host "1: Oxide"
    Write-Host "2: Carbon"
    Write-Host "3: Vanilla (No Mods)"
    Write-Host ""
    $Choice = Read-Menu "Would you like to install Oxide or Carbon?"
    if ($Choice -notin '1', '2', '3') {
        Write-Host "Please Enter 1, 2, or 3."
        Write-Host ""
    }
}

$ModName = ""
$ModURL = ""
if ($Choice -eq '1') {
    $ModName = "Oxide"
    $ModURL = if ($Branch -eq "staging") { $OxideStagingURL } else { $OxideReleaseURL }
}
elseif ($Choice -eq '2') {
    $ModName = "Carbon"
    $ModURL = if ($Branch -eq "staging") { $CarbonStagingURL } else { $CarbonReleaseURL }
}

#----------------------------------------------
# UpdateServer.bat
#----------------------------------------------

$UpdateServer = @()
$UpdateServer += @"
@echo off
REM UpdateServer.bat by lilciv
mode 110,20
color 02
title Updating Server...
cd /d "$ForceInstall"
set "attempt=0"
:rustupdate
set /a attempt+=1
"$SteamCMD\steamcmd.exe" +force_install_dir "$ForceInstall" +login anonymous +app_update $AppUpdate +quit
if "%errorlevel%"=="0" goto rustupdated
echo.
echo $RustName update failed. Make sure your server is stopped. Attempt %attempt% of $MaxAttempts.
if %attempt% LSS $MaxAttempts goto rustwait
choice /c yn /m "Do you want to try again?: "
if errorlevel 2 goto rustskipped
set "attempt=0"
:rustwait
echo Trying again in 5 seconds...
timeout /t 5 /nobreak >nul
goto rustupdate
:rustskipped
echo.
echo WARNING: $RustName was NOT updated.
goto rustdone
:rustupdated
echo.
echo $RustName Updated!
:rustdone
"@

if ($ModName) {
    if (!(($ModName -eq "Carbon") -and ($Branch -eq "staging"))) {
        $UpdateServer += "pause"
    }
    if ($ModName -eq "Carbon") {
        $UpdateServer += @"
echo.
choice /c yn /m "Do you want to update Carbon now?: "
if errorlevel 2 goto moddone
"@
    }
    $UpdateServer += @"
set "attempt=0"
:modupdate
set /a attempt+=1
curl $CurlOpts "$ModURL" --output ${ModName}Mod.zip
if not "%errorlevel%"=="0" goto modfailed
powershell -command "Expand-Archive -Force -ErrorAction Stop ${ModName}Mod.zip ./"
if not "%errorlevel%"=="0" goto modfailed
del ${ModName}Mod.zip
echo.
echo $ModName Updated!
goto moddone
:modfailed
if exist ${ModName}Mod.zip del ${ModName}Mod.zip
echo.
echo $ModName update failed. Make sure your server is stopped. Attempt %attempt% of $MaxAttempts.
if %attempt% LSS $MaxAttempts goto modwait
choice /c yn /m "Do you want to try again?: "
if errorlevel 2 goto modskipped
set "attempt=0"
:modwait
echo Trying again in 5 seconds...
timeout /t 5 /nobreak >nul
goto modupdate
:modskipped
echo.
echo WARNING: $ModName was NOT updated.
:moddone
"@
}

$UpdateServer += @"
echo.
choice /c yn /m "Do you want to run your server now?: "
if errorlevel 2 exit
mode 120,30
title %comspec%
StartServer.bat
"@

Save-File "$ForceInstall\UpdateServer.bat" $UpdateServer

#----------------------------------------------
# Framework Install
#----------------------------------------------

if ($ModName) {
    Set-Title "Installing $ModName..."
    if (Get-Download $ModName $ModURL "${ModName}Mod.zip" -Unzip) {
        Show-Banner "$ModName installed!"
        Write-Host ""
    }
    else {
        Show-Banner "WARNING: $ModName was NOT installed."
        Write-Host "Setup will continue without it. Run UpdateServer.bat later to try installing it again."
        Write-Host ""
        Pause
        Clear-Host
    }
}

#----------------------------------------------
# Map Type + RustEdit
#----------------------------------------------

Set-Title "Setting Up Your Server"
$CustomMap = Read-YesNo "Are you using a custom map file? (For normal/first time installs, you likely aren't)"
Clear-Host

if ($CustomMap) {
    $WipeNote = "Be sure to check your custom map link in your startup batch file!"
    if (Read-YesNo "Do you want to install the RustEdit DLL? (You usually need this for custom maps)") {
        Set-Title "Installing RustEdit DLL..."
        if (Get-Download "RustEdit DLL" $RustEditURL "$ForceInstall\RustDedicated_Data\Managed\Oxide.Ext.RustEdit.dll") {
            Show-Banner "RustEdit DLL installed!"
        }
        else {
            Show-Banner "WARNING: The RustEdit DLL was NOT installed."
            Write-Host "Setup will continue without it, but your custom map may not work properly until it is added."
            Write-Host ""
            Pause
            Clear-Host
        }
    }
    Write-Host ""
    Set-Title "Creating Your Startup File (Custom Map)..."
}
else {
    $WipeNote = "Be sure to change your map seed in your startup batch file!"
    Set-Title "Creating Your Startup File..."
}

#----------------------------------------------
# Startup Parameters
#----------------------------------------------

$ServerPort = Read-Number "Enter your server port (Default: 28015)" "28015"
$RCONPort = Read-Number "Enter your RCON port (Default: 28016)" "28016"
$QueryPort = Read-Number "Enter your server query port (Default: 28017)" "28017"
do {
    Write-Host "Don't have any spaces in the identity name!"
    $Identity = Read-Value "Enter your server identity (Default: RustServer)" "RustServer"
} while ($Identity.Contains(" "))

if ($CustomMap) {
    $LevelURL = Read-Value "Enter your custom map URL (Must be a direct download link!)" $DefaultMapURL
}
else {
    $Seed = Read-Number "Enter your map seed (Default: 1337)" "1337"
    $WorldSize = Read-Number "Enter your world size (Default: 4500)" "4500"
}

$MaxPlayers = Read-Number "Enter the max players (Default: 150)" "150"
$Hostname = Read-Value "Enter your server's hostname (How it appears on the server browser)" "A Simple Rust Server"
$Description = Read-Value "Enter your server's description" "An unconfigured Rust server."
$RCONPW = Read-Value "Enter your RCON password (make it secure!)" "ChangeThisPlease"
$ServerURL = Read-Value "Enter your Server URL (Ex: Your Discord invite link. Can be blank if you don't have one)" ""
Write-Host "Reminder: Your Header Image link MUST contain ONLY the picture, at 1024x512 size"
$HeaderImage = Read-Value "Enter your Server Header Image (Can be blank if you don't have one)" ""

#----------------------------------------------
# StartServer.bat
#----------------------------------------------

$StartServer = @()
$StartServer += @"
@echo off
:start
RustDedicated.exe -batchmode ^
-logFile "${Identity}_logs.txt" ^
"@
if ($CustomMap) {
    $StartServer += "-levelurl `"$LevelURL`" ^"
}
$StartServer += @"
+server.queryport $QueryPort ^
+server.port $ServerPort ^
"@
if (!$CustomMap) {
    $StartServer += @"
+server.level "Procedural Map" ^
+server.seed $Seed ^
+server.worldsize $WorldSize ^
"@
}
$StartServer += @"
+server.maxplayers $MaxPlayers ^
+server.hostname "$Hostname" ^
+server.description "$Description" ^
+server.headerimage "$HeaderImage" ^
+server.url "$ServerURL" ^
+server.identity "$Identity" ^
+rcon.port $RCONPort ^
+rcon.password "$RCONPW" ^
+rcon.web 1
goto start
"@

Save-File "$ForceInstall\StartServer.bat" $StartServer

#----------------------------------------------
# WipeServer.bat
#----------------------------------------------

$WipeServer = @"
@echo off
REM WipeServer.bat by lilciv
set "identity=$Identity"
REM If you change your server identity, change the name on the line above to match.
mode 110,20
color 02
echo This file will allow you to wipe your server. Be sure you want to continue.
echo.
pause
echo.
choice /c yn /m "Do you want to wipe Blueprints?: "
if errorlevel 2 goto wipemap
if errorlevel 1 goto wipebp
:wipebp
echo.
echo WARNING: THIS WILL WIPE YOUR SERVER'S MAP, PLAYER, TEAM, CLAN, AND BLUEPRINT DATA. BE SURE YOU WANT TO CONTINUE.
pause
echo.
cd /d "%~dp0server\%identity%" || goto wipefailed
del *.sav
del *.sav.*
del *.map
del *_occlusion_*.dat
del *_oceanpatrol_*.dat
del *.navmesh
REM Delete every database except player.tokens, which holds the Rust+ pairings
for %%F in (*.db *.db-*) do if /i not "%%~nF"=="player.tokens" del "%%F"
goto finishbp
:wipemap
echo.
echo WARNING: THIS WILL WIPE YOUR SERVER'S MAP, PLAYER, TEAM, AND CLAN DATA. BE SURE YOU WANT TO CONTINUE.
pause
echo.
cd /d "%~dp0server\%identity%" || goto wipefailed
del *.sav
del *.sav.*
del *.map
del *_occlusion_*.dat
del *_oceanpatrol_*.dat
del *.navmesh
del player.deaths.*
del player.identities.*
del player.states.*
del relationship.*
del clans.*
del sv.files.*
del sv.ugc_moderation.*
del nexus.*
goto finishmap
:finishbp
echo.
echo Server has been Map and BP Wiped!
echo.
echo $WipeNote
echo Don't forget to delete any necessary plugin data!
echo.
pause
exit
:finishmap
echo.
echo Server has been Map Wiped!
echo.
echo $WipeNote
echo Don't forget to delete any necessary plugin data!
echo.
pause
exit
:wipefailed
echo.
echo ERROR: Could not open the server data folder. Nothing was wiped.
echo.
pause
"@

Save-File "$ForceInstall\WipeServer.bat" $WipeServer

#----------------------------------------------
# server.cfg
#----------------------------------------------

$CFGLocation = "$ForceInstall\server\$Identity\cfg"
if (!(Test-Path -LiteralPath $CFGLocation)) {
    New-Item -Path $CFGLocation -ItemType Directory | Out-Null
}
Save-File "$CFGLocation\server.cfg" 'fps.limit "60"'

#----------------------------------------------
# Admin
#----------------------------------------------

Clear-Host
$AddAdmin = Read-YesNo "Do you want to add yourself as an admin on the server now?"
Clear-Host

if ($AddAdmin) {
    Write-Host "If you do not know your SteamID, please go here: https://www.businessinsider.com/how-to-find-steam-id"
    Write-Host ""
    Write-Host "Admin and Moderator users are stored in the users.cfg file located here: $CFGLocation"
    Write-Host ""
    # The default is not a valid SteamID, don't worry!
    $SteamID = Read-Number "Enter your Steam64 ID" "12345678901234567"
    Save-File "$CFGLocation\users.cfg" "ownerid $SteamID `"unknown`" `"no reason`""
    Clear-Host
}

#----------------------------------------------
# Finish
#----------------------------------------------

Write-Host "All finished! You will see three batch files in ${ForceInstall}:"
Write-Host ""
Write-Host "StartServer.bat is to launch your server."
Write-Host "UpdateServer.bat is to update your server (and Oxide or Carbon if installed) come force wipe."
Write-Host "WipeServer.bat is to wipe your server. You will be given the choice of just a map or a full blueprint wipe."
Write-Host ""
if (Read-YesNo "Do you want to run your new server now?") {
    Set-Location -LiteralPath $ForceInstall
    Start-Process StartServer.bat
}
