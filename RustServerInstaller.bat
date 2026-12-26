@echo off
REM Rust Server Installer (v4.0.0) by lilciv
mode 130,25 & color 02

set "curlopts=-fSL --connect-timeout 30 --speed-limit 1 --speed-time 60"
set "maxattempts=3"
set "steamcmdurl=https://client-update.steamstatic.com/installer/steamcmd.zip"
set "oxidereleaseurl=https://github.com/OxideMod/Oxide.Rust/releases/latest/download/Oxide.Rust.zip"
set "oxidestagingurl=https://downloads.oxidemod.com/artifacts/Oxide.Rust/staging/Oxide.Rust.zip"
set "carbonreleaseurl=https://github.com/CarbonCommunity/Carbon.Core/releases/download/production_build/Carbon.Windows.Release.zip"
set "carbonstagingurl=https://github.com/CarbonCommunity/Carbon/releases/download/staging_build/Carbon.Windows.Debug.zip"
set "rustediturl=https://github.com/k1lly0u/Oxide.Ext.RustEdit/raw/master/Oxide.Ext.RustEdit.dll"
set "defaultmapurl=https://www.dropbox.com/s/ig1ds1m3q5hnflj/proc_install_1.0.map?dl=1"

title Rust Server Installer - lilciv
echo This script will install a Rust Server on your computer.
echo.
pause
cls

set "missing="
where curl >nul 2>nul
if errorlevel 1 set "missing=curl"
where powershell >nul 2>nul
if errorlevel 1 set "missing=PowerShell"
if defined missing set "fatal=%missing% was not found. This script needs Windows 10 (1803) or newer."
if defined missing goto fatalerror

REM  SteamCMD
title Installing SteamCMD...
:asksteamcmd
echo Enter the location you want SteamCMD installed (Default: C:\SteamCMD)
echo.
call :ask steamcmd "C:\SteamCMD" "Location: "
set "steamcmd=%steamcmd:"=%"
call :enterdir "%steamcmd%"
if errorlevel 1 goto asksteamcmd
set "fatal=SteamCMD could not be installed, so setup cannot continue."
call :fetch "SteamCMD" "%steamcmdurl%" "SteamCMD.zip" unzip
if errorlevel 1 goto fatalerror
call :banner "SteamCMD installed!"

REM  Server Branch
:branchmenu
title Setting Up Your Server
echo.
echo Pick Your Server Branch
echo.
echo 1: Main Branch Server
echo 2: Staging Branch Server
echo.
call :askmenu "Enter 1 or 2: "
if "%choice%"=="1" goto branchrelease
if "%choice%"=="2" goto branchstaging
echo Please Enter 1 or 2.
goto branchmenu

:branchrelease
set "branch=release"
set "rustname=Rust"
set "appupdate=258550"
set "defaultdir=C:\RustServer"
goto installrust

:branchstaging
set "branch=staging"
set "rustname=Rust Staging"
set "appupdate=258550 -beta staging"
set "defaultdir=C:\RustStagingServer"

REM  Rust Server Install
:installrust
echo WARNING: Be sure there is not an existing Rust Server installation in this directory.
echo The folder should either be empty or non-existent.
echo.
echo Enter the location you want the %rustname% Server installed (Default: %defaultdir%)
echo.
call :ask forceinstall "%defaultdir%" "Location: "
set "forceinstall=%forceinstall:"=%"
call :enterdir "%forceinstall%"
if errorlevel 1 goto installrust
title Installing %rustname% Server...
set "attempt=0"

:rustdownload
set /a attempt+=1
"%steamcmd%\steamcmd.exe" +force_install_dir "%forceinstall%" +login anonymous +app_update %appupdate% +quit
set "steamexit=%errorlevel%"
if not exist "%forceinstall%\RustDedicated.exe" goto rustfailed
if "%steamexit%"=="0" goto rustinstalled
REM Check if Steam reports the server as fully installed
findstr /r "StateFlags.*[^0-9]4[^0-9]" "%forceinstall%\steamapps\appmanifest_258550.acf" >nul 2>nul
if not errorlevel 1 goto rustinstalled

:rustfailed
call :retry "%rustname% Server download failed. Check your internet connection and free disk space."
if not errorlevel 1 goto rustdownload
set "fatal=%rustname% Server could not be installed, so setup cannot continue."
goto fatalerror

:rustinstalled
call :banner "%rustname% Server Installed!"

REM Framework Choice
:modmenu
title Setting Up Your Server
echo 1: Oxide
echo 2: Carbon
echo 3: Vanilla (No Mods)
echo.
call :askmenu "Would you like to install Oxide or Carbon?: "
if "%choice%"=="1" goto modoxide
if "%choice%"=="2" goto modcarbon
if "%choice%"=="3" goto modvanilla
echo Please Enter 1, 2, or 3.
echo.
goto modmenu

:modoxide
set "modname=Oxide"
set "modurl=%oxidereleaseurl%"
if "%branch%"=="staging" set "modurl=%oxidestagingurl%"
goto installmod

:modcarbon
set "modname=Carbon"
set "modurl=%carbonreleaseurl%"
if "%branch%"=="staging" set "modurl=%carbonstagingurl%"
goto installmod

:modvanilla
set "modname="
set "modurl="
call :writeupdate
goto mapmenu

:installmod
title Installing %modname%...
call :writeupdate
call :fetch "%modname%" "%modurl%" "%modname%Mod.zip" unzip
if errorlevel 1 goto modskipped
call :banner "%modname% installed!"
echo.
goto mapmenu

:modskipped
call :banner "WARNING: %modname% was NOT installed."
echo Setup will continue without it. Run UpdateServer.bat later to try installing it again.
echo.
pause
cls

REM  Map Type + RustEdit
:mapmenu
title Setting Up Your Server
set "maptype=procedural"
set "wipenote=Be sure to change your map seed in your startup batch file!"
choice /c yn /m "Are you using a custom map file? (For normal/first time installs, you likely aren't): "
cls
if errorlevel 2 goto configure

set "maptype=custom"
set "wipenote=Be sure to check your custom map link in your startup batch file!"
choice /c yn /m "Do you want to install the RustEdit DLL? (You usually need this for custom maps): "
echo.
if errorlevel 2 goto configure

title Installing RustEdit DLL...
call :fetch "RustEdit DLL" "%rustediturl%" "%forceinstall%\RustDedicated_Data\Managed\Oxide.Ext.RustEdit.dll"
if errorlevel 1 goto rusteditskipped
call :banner "RustEdit DLL installed!"
echo.
goto configure

:rusteditskipped
call :banner "WARNING: The RustEdit DLL was NOT installed."
echo Setup will continue without it, but your custom map may not work properly until it is added.
echo.
pause
cls

REM  Define Startup Parameters
:configure
title Creating Your Startup File...
if "%maptype%"=="custom" title Creating Your Startup File (Custom Map)...
call :asknumber serverport "28015" "Enter your server port (Default: 28015): "
call :asknumber rconport "28016" "Enter your RCON port (Default: 28016): "
call :asknumber queryport "28017" "Enter your server query port (Default: 28017): "
:askidentity
echo Don't have any spaces in the identity name!
call :ask identity "RustServer" "Enter your server identity (Default: RustServer): "
if not "%identity%"=="%identity: =%" goto askidentity
if "%maptype%"=="custom" goto askcustom

call :asknumber seed "1337" "Enter your map seed (Default: 1337): "
call :asknumber worldsize "4500" "Enter your world size (Default: 4500): "
goto askcommon

:askcustom
call :ask levelurl "%defaultmapurl%" "Enter your custom map URL (Must be a direct download link!): "

:askcommon
call :asknumber maxplayers "150" "Enter the max players (Default: 150): "
call :ask hostname "A Simple Rust Server" "Enter your server's hostname (How it appears on the server browser): "
call :ask description "An unconfigured Rust server." "Enter your server's description: "
call :ask rconpw "ChangeThisPlease" "Enter your RCON password (make it secure!): "
call :ask serverurl "" "Enter your Server URL (Ex: Your Discord invite link. Can be blank if you don't have one): "
echo Reminder: Your Header Image link MUST contain ONLY the picture, at 1024x512 size
call :ask headerimage "" "Enter your Server Header Image (Can be blank if you don't have one): "

set "cfgdir=%forceinstall%\server\%identity%\cfg"
cd /d "%forceinstall%"
call :writestart
call :writewipe
if not exist "%cfgdir%\" md "%cfgdir%"
(
	echo fps.limit "60"
)>"%cfgdir%\server.cfg"

set "missing="
if not exist "%forceinstall%\StartServer.bat" set "missing=StartServer.bat"
if not exist "%forceinstall%\UpdateServer.bat" set "missing=UpdateServer.bat"
if not exist "%forceinstall%\WipeServer.bat" set "missing=WipeServer.bat"
if not exist "%cfgdir%\server.cfg" set "missing=server.cfg"
if defined missing set "fatal=%missing% could not be created. Check that you have permission to write to %forceinstall%"
if defined missing goto fatalerror

REM Add Admin
cls
choice /c yn /m "Do you want to add yourself as an admin on the server now?: "
cls
if errorlevel 2 goto finish

echo If you do not know your SteamID, please go here: https://www.businessinsider.com/how-to-find-steam-id
echo.
echo Admin and Moderator users are stored in the users.cfg folder located here: %cfgdir%
echo.
REM The default is not a valid SteamID, don't worry!
call :asknumber steamid "12345678901234567" "Enter your Steam64 ID: "
(
	echo ownerid %steamid% "unknown" "no reason"
)>"%cfgdir%\users.cfg"
cls

REM Finish
:finish
echo All finished! You will see three batch files in %forceinstall%:
echo.
echo StartServer.bat is to launch your server.
echo UpdateServer.bat is to update your server (and Oxide if it was installed) come force wipe.
echo WipeServer.bat is to wipe your server. You will be given the choice of just a map or a full blueprint wipe.
echo.
choice /c yn /m "Do you want to run your new server now?: "
echo.
if errorlevel 2 exit

cd /d "%forceinstall%"
mode 120,30
title %comspec%
StartServer.bat
exit /b

REM Error Checking
:fatalerror
title Setup Failed
echo.
echo ERROR: %fatal%
echo.
pause
exit

REM Format Checking
:ask
set "%~1=%~2"
set /p "%~1=%~3"
echo.
exit /b

:asknumber
call :ask %1 %2 %3
call set "number=%%%~1%%"
set "invalid="
for /f "delims=0123456789" %%A in ("%number%") do set "invalid=1"
if not defined invalid exit /b
echo Please enter numbers only.
goto asknumber

:askmenu
set "choice="
set /p "choice=%~1"
if defined choice set "choice=%choice:~0,1%"
cls
exit /b

:banner
cls
echo %~1
echo ------------------------------
exit /b

REM Folder Creation and Unzip Logic
:enterdir
if not exist "%~1\" md "%~1"
cd /d "%~1" && exit /b 0
echo.
echo Could not create or open "%~1". Please check the path and try again.
echo.
exit /b 1

:fetch
set "attempt=0"
:fetchattempt
set /a attempt+=1
if exist "%~3" del "%~3"
curl %curlopts% "%~2" --output "%~3"
if not "%errorlevel%"=="0" goto fetchfailed
if not exist "%~3" goto fetchfailed
if not "%~4"=="unzip" exit /b 0
powershell -command "Expand-Archive -Force -ErrorAction Stop %~3 ./"
if not "%errorlevel%"=="0" goto fetchfailed
del "%~3"
exit /b 0
:fetchfailed
if exist "%~3" del "%~3"
call :retry "%~1 download or install failed."
if not errorlevel 1 goto fetchattempt
exit /b 1

REM Retry Logic
:retry
echo.
echo %~1 Attempt %attempt% of %maxattempts%.
if %attempt% LSS %maxattempts% goto retrywait
choice /c yn /m "Do you want to try again?: "
if errorlevel 2 exit /b 1
set "attempt=0"
:retrywait
echo Trying again in 5 seconds...
timeout /t 5 /nobreak >nul
exit /b 0

REM UpdateServer.bat
:writeupdate
(
	echo @echo off
	echo REM UpdateServer.bat by lilciv
	echo mode 110,20
	echo color 02
	echo title Updating Server...
	echo cd /d "%forceinstall%"
	echo set "attempt=0"
	echo :rustupdate
	echo set /a attempt+=1
	echo "%steamcmd%\steamcmd.exe" +force_install_dir "%forceinstall%" +login anonymous +app_update %appupdate% +quit
	echo if "%%errorlevel%%"=="0" goto rustupdated
	echo echo.
	echo echo %rustname% update failed. Make sure your server is stopped. Attempt %%attempt%% of %maxattempts%.
	echo if %%attempt%% LSS %maxattempts% goto rustwait
	echo choice /c yn /m "Do you want to try again?: "
	echo if errorlevel 2 goto rustskipped
	echo set "attempt=0"
	echo :rustwait
	echo echo Trying again in 5 seconds...
	echo timeout /t 5 /nobreak ^>nul
	echo goto rustupdate
	echo :rustskipped
	echo echo.
	echo echo WARNING: %rustname% was NOT updated.
	echo goto rustdone
	echo :rustupdated
	echo echo.
	echo echo %rustname% Updated!
	echo :rustdone
)>UpdateServer.bat
if defined modname call :writemodupdate
(
	echo echo.
	echo choice /c yn /m "Do you want to run your server now?: "
	echo if errorlevel 2 exit
	echo mode 120,30
	echo title %comspec%
	echo StartServer.bat
)>>UpdateServer.bat
exit /b

:writemodupdate
(
	if not "%modname%-%branch%"=="Carbon-staging" echo pause
	if "%modname%"=="Carbon" (
		echo echo.
		echo choice /c yn /m "Do you want to update Carbon now?: "
		echo if errorlevel 2 goto moddone
	)
	echo set "attempt=0"
	echo :modupdate
	echo set /a attempt+=1
	echo curl %curlopts% "%modurl%" --output %modname%Mod.zip
	echo if not "%%errorlevel%%"=="0" goto modfailed
	echo powershell -command "Expand-Archive -Force -ErrorAction Stop %modname%Mod.zip ./"
	echo if not "%%errorlevel%%"=="0" goto modfailed
	echo del %modname%Mod.zip
	echo echo.
	echo echo %modname% Updated!
	echo goto moddone
	echo :modfailed
	echo if exist %modname%Mod.zip del %modname%Mod.zip
	echo echo.
	echo echo %modname% update failed. Make sure your server is stopped. Attempt %%attempt%% of %maxattempts%.
	echo if %%attempt%% LSS %maxattempts% goto modwait
	echo choice /c yn /m "Do you want to try again?: "
	echo if errorlevel 2 goto modskipped
	echo set "attempt=0"
	echo :modwait
	echo echo Trying again in 5 seconds...
	echo timeout /t 5 /nobreak ^>nul
	echo goto modupdate
	echo :modskipped
	echo echo.
	echo echo WARNING: %modname% was NOT updated.
	echo :moddone
)>>UpdateServer.bat
exit /b

REM StartServer.bat
:writestart
(
	echo @echo off
	echo :start
	echo RustDedicated.exe -batchmode ^^
	echo -logFile "%identity%_logs.txt" ^^
	if "%maptype%"=="custom" echo -levelurl "%levelurl%" ^^
	echo +server.queryport %queryport% ^^
	echo +server.port %serverport% ^^
	if "%maptype%"=="procedural" (
		echo +server.level "Procedural Map" ^^
		echo +server.seed %seed% ^^
		echo +server.worldsize %worldsize% ^^
	)
	echo +server.maxplayers %maxplayers% ^^
	echo +server.hostname "%hostname%" ^^
	echo +server.description "%description%" ^^
	echo +server.headerimage "%headerimage%" ^^
	echo +server.url "%serverurl%" ^^
	echo +server.identity "%identity%" ^^
	echo +rcon.port %rconport% ^^
	echo +rcon.password "%rconpw%" ^^
	echo +rcon.web 1
	echo goto start
)>StartServer.bat
exit /b

REM WipeServer.bat
:writewipe
(
	echo @echo off
	echo REM WipeServer.bat by lilciv
	echo set "identity=%identity%"
	echo REM If you change your server identity, change the name on the line above to match.
	echo mode 110,20
	echo color 02
	echo echo This file will allow you to wipe your server. Be sure you want to continue.
	echo echo.
	echo pause
	echo echo.
	echo choice /c yn /m "Do you want to wipe Blueprints?: "
	echo if errorlevel 2 goto wipemap
	echo if errorlevel 1 goto wipebp
	echo :wipebp
	echo echo.
	echo echo WARNING: THIS WILL WIPE YOUR SERVER'S MAP, PLAYER, TEAM, CLAN, AND BLUEPRINT DATA. BE SURE YOU WANT TO CONTINUE.
	echo pause
	echo echo.
	echo cd /d "%%~dp0server\%%identity%%" ^|^| goto wipefailed
	echo del *.sav
	echo del *.sav.*
	echo del *.map
	echo del *_occlusion_*.dat
	echo del *_oceanpatrol_*.dat
	echo del *.navmesh
	echo REM Delete every database except player.tokens, which holds the Rust+ pairings
	echo for %%%%F in (*.db *.db-*^) do if /i not "%%%%~nF"=="player.tokens" del "%%%%F"
	echo goto finishbp
	echo :wipemap
	echo echo.
	echo echo WARNING: THIS WILL WIPE YOUR SERVER'S MAP, PLAYER, TEAM, AND CLAN DATA. BE SURE YOU WANT TO CONTINUE.
	echo pause
	echo echo.
	echo cd /d "%%~dp0server\%%identity%%" ^|^| goto wipefailed
	echo del *.sav
	echo del *.sav.*
	echo del *.map
	echo del *_occlusion_*.dat
	echo del *_oceanpatrol_*.dat
	echo del *.navmesh
	echo del player.deaths.*
	echo del player.identities.*
	echo del player.states.*
	echo del relationship.*
	echo del clans.*
	echo del sv.files.*
	echo del sv.ugc_moderation.*
	echo del nexus.*
	echo goto finishmap
	echo :finishbp
	echo echo.
	echo echo Server has been Map and BP Wiped!
	echo echo.
	echo echo %wipenote%
	echo echo Don't forget to delete any necessary plugin data!
	echo echo.
	echo pause
	echo exit
	echo :finishmap
	echo echo.
	echo echo Server has been Map Wiped!
	echo echo.
	echo echo %wipenote%
	echo echo Don't forget to delete any necessary plugin data!
	echo echo.
	echo pause
	echo exit
	echo :wipefailed
	echo echo.
	echo echo ERROR: Could not open the server data folder. Nothing was wiped.
	echo echo.
	echo pause
)>WipeServer.bat
exit /b
