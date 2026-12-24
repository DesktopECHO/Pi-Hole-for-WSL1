@ECHO OFF
SETLOCAL ENABLEEXTENSIONS
@CHCP 65001 > NUL
TITLE Pi-hole for Windows Installer

:: ===========================================================================
:: CONFIGURATION
:: ===========================================================================
SET "DEBIAN_URL=https://salsa.debian.org/debian/WSL/-/raw/cef1a29b4373fa5c69a0cd000dd7941fbdf9e193/x64/install.tar.gz?inline=false"
SET "PREREQ_URL=https://github.com/DesktopECHO/Pi-Hole-for-WSL1/archive/refs/heads/master.zip"
SET "IMG_NAME=Debian.tar.gz"
:: SHA-256 of the image at DEBIAN_URL, update it whenever DEBIAN_URL changes
SET "IMG_SHA256=C7958F0DD4BEB477F138D4662D3C8FAD2B451FFB9FEDD82BCB515A712E3282A6"
SET "PORT=60080"
SET "PORT_TLS=60443"
SET "BLOCKLIST=https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"

:: ===========================================================================
:: ADMIN CHECK
:: ===========================================================================
NET SESSION >NUL 2>&1
IF %ERRORLEVEL% NEQ 0 (
    ECHO.
    ECHO You need to run the Pi-hole installer with administrative rights.
    ECHO Is User Account Control enabled?
    PAUSE
    GOTO ENDSCRIPT
)
ECHO Administrator check passed...

:: ===========================================================================
:: WSL CHECK
:: ===========================================================================
POWERSHELL -Command "$WSL = Get-WindowsOptionalFeature -Online -FeatureName 'Microsoft-Windows-Subsystem-Linux'; if ($WSL.State -eq 'Disabled') {Enable-WindowsOptionalFeature -FeatureName $WSL.FeatureName -Online}"

:INPUTS
CLS
ECHO.-------------------------------- 
ECHO. Pi-hole for Windows v.20261224
ECHO.-------------------------------- 
ECHO.

:: ===========================================================================
:: INSTALL LOCATION
:: ===========================================================================
SET "PRGP=%PROGRAMFILES%"
SET /P "PRGP=Set Pi-hole install location, or hit enter for default [%PROGRAMFILES%] -> "
:: Remove trailing backslash if present
IF "%PRGP:~-1%"=="\" SET "PRGP=%PRGP:~0,-1%"
SET "INSTALL_DIR=%PRGP%\Pi-hole"

IF EXIST "%INSTALL_DIR%" (
    ECHO.
    ECHO Pi-hole folder already exists, uninstall Pi-hole first.
    PAUSE
    GOTO INPUTS
)

:: Check for existing WSL distro
WSL.EXE -d Pi-hole -e . > "%TEMP%\InstCheck.tmp" 2>NUL
FOR /f %%i in ("%TEMP%\InstCheck.tmp") do set CHKIN=%%~zi
IF "%CHKIN%"=="0" (
    ECHO.
    ECHO Existing Pi-hole installation detected, uninstall Pi-hole first.
    PAUSE
    GOTO INPUTS
)
ECHO.

:: ===========================================================================
:: DOWNLOADS
:: ===========================================================================
:: Reuse an image from an earlier run if its SHA-256 matches, else download it
SET "DLTRY=0"
IF NOT EXIST "%TEMP%\%IMG_NAME%" GOTO DLIMG
ECHO Checking previously downloaded Debian image . . .
CALL :CHECKIMG
IF NOT ERRORLEVEL 1 (
    ECHO SHA-256 matches, using the existing image . . .
    GOTO IMGOK
)
ECHO SHA-256 does not match, downloading it again . . .

:DLIMG
IF EXIST "%TEMP%\%IMG_NAME%" DEL /F "%TEMP%\%IMG_NAME%"
SET /A DLTRY+=1
IF %DLTRY% GTR 5 (
    ECHO.
    ECHO Unable to download a valid Debian image, check your Internet connection and try again.
    PAUSE
    GOTO ENDSCRIPT
)
ECHO Downloading Debian 13 (Trixie) from https://salsa.debian.org . . .
POWERSHELL.EXE -Command "Start-BitsTransfer -Source '%DEBIAN_URL%' -Destination '%TEMP%\%IMG_NAME%'" >NUL 2>&1
CALL :CHECKIMG
IF ERRORLEVEL 1 GOTO DLIMG

:IMGOK

IF NOT EXIST "%INSTALL_DIR%" MKDIR "%INSTALL_DIR%"
PUSHD "%INSTALL_DIR%"
IF NOT EXIST "logs" MKDIR "logs"
IF EXIST PH4WSL1.zip DEL PH4WSL1.zip

ECHO Downloading prerequisite packages . . .
:DLPRQ
POWERSHELL.EXE -Command "$ProgressPreference = 'SilentlyContinue'; Invoke-WebRequest -Uri '%PREREQ_URL%' -OutFile 'PH4WSL1.zip'" > NUL 2>&1
IF NOT EXIST PH4WSL1.zip GOTO DLPRQ

:: Extract Prerequisites and LXRunOffline
POWERSHELL.EXE -Command "Expand-Archive -Force 'PH4WSL1.zip'; Remove-Item 'PH4WSL1.zip'"
POWERSHELL.EXE -Command "Expand-Archive -Force -Path '.\PH4WSL1\Pi-Hole-for-WSL1-master\LxRunOffline-v3.5.0-33-gbdc6d7d-msvc.zip' -DestinationPath '%TEMP%'; Copy-Item '%TEMP%\LxRunOffline-v3.5.0-33-gbdc6d7d-msvc\LxRunOffline.exe' '%INSTALL_DIR%'"

:: Permissions
FOR /F "usebackq delims=" %%v IN (`PowerShell -Command "whoami"`) DO set "WAI=%%v"
ICACLS "%INSTALL_DIR%" /grant "%WAI%:(CI)(OI)F" > NUL

:: Define Runner Variable for easier calls
SET "GO="%INSTALL_DIR%\LxRunOffline.exe" r -n Pi-hole -c"

:: ===========================================================================
:: GENERATE UNINSTALL SCRIPT
:: ===========================================================================
(
    ECHO @ECHO OFF ^& CLS ^& NET SESSION ^>NUL 2^>^&1
    ECHO IF %%ERRORLEVEL%% == 0 ^(ECHO Pi-hole Uninstaller: Close window to abort or
    ECHO ^)ELSE ^(ECHO Please run uninstaller with admin rights! ^&^& pause ^&^& EXIT^)
    ECHO PAUSE ^& ECHO. ^& ECHO Uninstalling Pi-hole . . .
    ECHO COPY /Y "%INSTALL_DIR%\LxRunOffline.exe" "%TEMP%" ^> NUL 2^>^&1
    ECHO SCHTASKS /Delete /TN:"Pi-hole for Windows" /F ^> NUL 2^>^&1
    ECHO NetSH AdvFirewall Firewall del rule name="Pi-hole DNS Server"
    ECHO NetSH AdvFirewall Firewall del rule name="Pi-hole SSH"
    ECHO %INSTALL_DIR:~0,2% ^& CD "%INSTALL_DIR%" ^& WSLCONFIG /T Pi-hole ^> NUL 2^>^&1
    ECHO "%TEMP%\LxRunOffline.exe" ur -n Pi-hole ^> NUL 2^>^&1 ^& CD ..
    ECHO ECHO. ^& ECHO Uninstall Complete!
    ECHO START /MIN "Uninstall" "CMD.EXE" /C RD /S /Q "%INSTALL_DIR%"
) > "%INSTALL_DIR%\Pi-hole Uninstall.cmd"

:: ===========================================================================
:: INSTALL DISTRO
:: ===========================================================================
ECHO|SET /p="Installing Debian . . ."
START /WAIT /MIN "Installing Debian, one moment please..." "LxRunOffline.exe" "i" "-n" "Pi-hole" "-f" "%TEMP%\%IMG_NAME%" "-d" "."

:: Firewall Rules
NetSH AdvFirewall Firewall add rule name="Pi-hole DNS Server" dir=in action=allow program="%INSTALL_DIR%\rootfs\usr\bin\pihole-ftl" enable=yes > NUL
NetSH AdvFirewall Firewall add rule name="Pi-hole SSH"        dir=in action=allow program="%INSTALL_DIR%\rootfs\usr\sbin\sshd"      enable=yes > NUL

:: Debian packages
ECHO.
ECHO Please wait a few minutes for package installer . . .
FOR /f "tokens=2" %%a in ('nslookup . 2^>nul ^| findstr /C:"Address:"') do (set "DNS=nameserver %%a")
%GO% "echo -e '[network]\ngenerateResolvConf = false\n' > /etc/wsl.conf"
%GO% "dpkg --purge --force-all libdevmapper1.02.1 libargon2-1 dmsetup libsystemd-shared systemd systemd-sysv libsystemd-shared systemd libpam-systemd udev 2> /dev/null" > NUL
%GO% "rm -rf /etc/apt/apt.conf.d/20snapd.conf /etc/rc2.d/S01whoopsie /etc/init.d/console-setup.sh /etc/init.d/udev ; echo 'echo N 2' > /usr/sbin/runlevel ; chmod +x /usr/sbin/runlevel ; dpkg-divert --local --rename --add /sbin/initctl ; ln -fs /bin/true /sbin/initctl ; echo 'exit 0' > /usr/sbin/policy-rc.d ; chmod +x /usr/sbin/policy-rc.d" > NUL
%GO% "RUNLEVEL=0 dpkg -i --force-all ./PH4WSL1/Pi-Hole-for-WSL1-master/deb/*.deb 2> /dev/null" > "%INSTALL_DIR%\logs\Pi-hole package install.log"

:: Configure Setup
%GO% "cp ./PH4WSL1/Pi-Hole-for-WSL1-master/ss /.ss ; chmod +x /.ss ; cp /.ss /bin/ss ; cp ./PH4WSL1/Pi-Hole-for-WSL1-master/pi-hole.conf /etc/unbound/unbound.conf.d/pi-hole.conf"
:: Unbound can start before WiFi is up. Keep probing and soon forget upstreams marked as down
:: If no upstream answers, reuse cached answers for up to a day after they expire
:: Newer Unbound (seen with 1.26.3) sets a send buffer size by default, which WSL1
:: does not support, and then fails to start. so-sndbuf: 0 keeps the system default
%GO% "echo -e 'server:\n    infra-keep-probing: yes\n    infra-host-ttl: 60\n    serve-expired: yes\n    serve-expired-ttl: 86400\n    serve-expired-client-timeout: 1800\n    so-sndbuf: 0' > /etc/unbound/unbound.conf.d/wsl1.conf"
%GO% "mkdir -p /etc/pihole ; touch /etc/network/interfaces"

:: Seed pihole.toml. An existing pihole.toml makes the Pi-hole installer skip its
:: dialogs, and FTL fills in the defaults for every setting not listed here.
(
    ECHO [dns]
    ECHO upstreams = [ "127.0.0.1#5335" ]
    ECHO hosts = [ "23.210.73.42 www.msftconnecttest.com", "131.107.255.255 dns.msftncsi.com" ]
    ECHO listeningMode = "NONE"
    ECHO [database]
    ECHO useWAL = false
    ECHO [webserver]
    ECHO port = "%PORT%o,%PORT_TLS%os,[::]:%PORT%o,[::]:%PORT_TLS%os"
    ECHO [ntp.ipv4]
    ECHO active = false
    ECHO [ntp.ipv6]
    ECHO active = false
    ECHO [ntp.sync]
    ECHO active = false
    ECHO [ntp.sync.rtc]
    ECHO utc = false
    ECHO [misc]
    ECHO dnsmasq_lines = [ "conf-file=/etc/pihole-wsl1.conf" ]
) > "%INSTALL_DIR%\PH4WSL1\pihole.toml"
%GO% "tr -d '\r' < ./PH4WSL1/pihole.toml > /etc/pihole/pihole.toml"

:: WSL1 fixes for Pi-hole. Safe to run repeatedly; reapplied after every update.
::  - Gravity builds its database in /run/shm
::  - Gravity cleans a copy of the old database for its backup. FTL keeps the live
::    one memory-mapped, and WSL1 cannot shrink a mapped file (disk I/O error)
::  - Pi-hole Core 6.7+ runs FTL as user 'pihole' and grants it port 53 through
::    ambient capabilities, which WSL1 lacks. It does honour file capabilities
::  - FTL drops DNS over TCP when it listens on all addresses, as WSL1 cannot tell
::    it which interface a connection used. Listen on this PC's IPv4 address
::    instead. With no network the file is left empty, and only UDP works
(
    ECHO #!/bin/bash
    ECHO C=/etc/pihole-wsl1.conf
    ECHO IP=$(ip route get 9.9.9.9 2^> /dev/null ^| grep -oP 'src \K\S+'^)
    ECHO if [ -n "$IP" ] ; then
    ECHO echo -e "bind-interfaces\nlisten-address=127.0.0.1\nlisten-address=$IP" ^> $C.new
    ECHO else
    ECHO echo -n ^> $C.new
    ECHO fi
    ECHO cmp -s $C.new $C ^&^& rm -f $C.new ^|^| mv -f $C.new $C
    ECHO G=/opt/pihole/gravity.sh
    ECHO F=/usr/bin/pihole-FTL
    ECHO chown pihole:pihole /run/shm/gravity 2^> /dev/null
    ECHO if [ -f $G ] ; then
    ECHO grep -q 'gravityTEMPfile=/run/shm/' $G ^|^| sed -i 's#gravityTEMPfile=.*#gravityTEMPfile=/run/shm/gravity/gravity-temp#' $G
    ECHO grep -q 'gravityDBfile}.bak' $G ^|^| sed -i -e '/antigravity;.*VACUUM/s#printf#cp -p "${gravityDBfile}" "${gravityDBfile}.bak" \^&\^& printf#' -e '/antigravity;.*VACUUM/s#-ni "${gravityDBfile}"#-ni "${gravityDBfile}.bak"#' -e 's#mv "${gravityDBfile}" "${gravityBCKfile}#mv "${gravityDBfile}.bak" "${gravityBCKfile}#' $G
    ECHO fi
    ECHO if [ -f $F ] ; then
    ECHO getcap $F ^| grep -q cap_net_bind_service ^|^| setcap CAP_NET_BIND_SERVICE,CAP_NET_RAW,CAP_NET_ADMIN,CAP_SYS_NICE,CAP_CHOWN+eip $F
    ECHO fi
) > "%INSTALL_DIR%\PH4WSL1\wsl1fix"
%GO% "tr -d '\r' < ./PH4WSL1/wsl1fix > /.wsl1fix ; chmod 755 /.wsl1fix ; /.wsl1fix"

:: Network watcher, started by the launcher. Pi-hole often starts before WiFi is up.
:: When this PC gets an IPv4 address or it changes, wait for the Windows Internet
:: check to finish, then restart FTL if it is not listening on that address.
:: It also restarts FTL or Unbound if one stops, or gives no reply 3 times in a row.
:: Both probes are answered locally, so an Internet outage does not cause restarts.
:: FTL closes a TCP connection that sends an empty message, unless it hangs. Unlike a
:: DNS query, this is not logged or added to the statistics.
:: Restarts are at least 60 seconds apart, and logged to /var/log/pihole/wsl1net.log
(
    ECHO #!/bin/bash
    ECHO C=/etc/pihole-wsl1.conf
    ECHO L=/var/log/pihole/wsl1net.log
    ECHO RUN=$(cat $C^)
    ECHO N=0
    ECHO declare -A HOLD GONE MUTE
    ECHO revive(^) {
    ECHO pgrep -f 'basic-install^|/opt/pihole/update^|dpkg^|apt-get' ^> /dev/null ^&^& return
    ECHO [ $SECONDS -lt ${HOLD[$1]:-0} ] ^&^& return
    ECHO echo "$(date -Is) $1 $2, restarting" ^>^> $L
    ECHO P=$(cat /run/$1.pid 2^> /dev/null^)
    ECHO if [ -n "$P" ] ^&^& [ "$(cat /proc/$P/comm 2> /dev/null)" = "$1" ] ^&^& kill $P ; then
    ECHO sleep 5
    ECHO [ "$(cat /proc/$P/comm 2> /dev/null)" = "$1" ] ^&^& kill -9 $P ^&^& sleep 1
    ECHO fi
    ECHO service $1 stop
    ECHO service $1 start
    ECHO HOLD[$1]=$((SECONDS+60^)^)
    ECHO GONE[$1]=0
    ECHO MUTE[$1]=0
    ECHO }
    ECHO check(^) {
    ECHO if pgrep -x $1 ^> /dev/null ; then
    ECHO GONE[$1]=0
    ECHO else
    ECHO GONE[$1]=$((${GONE[$1]:-0}+1^)^)
    ECHO [ ${GONE[$1]} -ge 2 ] ^&^& revive $1 "is not running"
    ECHO return
    ECHO fi
    ECHO [ $N -gt 0 ] ^&^& [ ${MUTE[$1]:-0} -eq 0 ] ^&^& return
    ECHO if "${@:2}" ^> /dev/null 2^>^&1 ; then
    ECHO MUTE[$1]=0
    ECHO else
    ECHO MUTE[$1]=$((${MUTE[$1]:-0}+1^)^)
    ECHO [ ${MUTE[$1]} -ge 3 ] ^&^& revive $1 "is not answering"
    ECHO fi
    ECHO }
    ECHO while sleep 5 ; do
    ECHO IP=$(ip route get 9.9.9.9 2^> /dev/null ^| grep -oP 'src \K\S+'^)
    ECHO if [ -n "$IP" ] ^&^& [ "$IP" != "$LAST" ] ; then
    ECHO sleep 15
    ECHO /.wsl1fix
    ECHO NEW=$(cat $C^)
    ECHO if [ "$NEW" != "$RUN" ] ^|^| ! timeout 3 bash -c "echo -n > /dev/tcp/$IP/53" ; then
    ECHO service pihole-FTL stop
    ECHO pihole-FTL --config dns.reply.host.IPv4 $IP
    ECHO service pihole-FTL start
    ECHO RUN=$NEW
    ECHO fi
    ECHO fi
    ECHO LAST=$IP
    ECHO N=$(((N+1^) %% 6^)^)
    ECHO check pihole-FTL timeout 5 bash -c 'exec 3^<^>/dev/tcp/127.0.0.1/53 ^|^| exit 1; printf "\0\0" ^>^&3; read -t 3 -n 1 ^<^&3; [ $? -le 128 ]'
    ECHO check unbound dig +time=3 +tries=1 @127.0.0.1 -p 5335 localhost
    ECHO done
) > "%INSTALL_DIR%\PH4WSL1\wsl1net"
%GO% "tr -d '\r' < ./PH4WSL1/wsl1net > /.wsl1net ; chmod 755 /.wsl1net"

:: Install Pi-hole
START /MIN "Pi-hole WSL1 Fix Monitor" %GO% "while : ; do /.wsl1fix ; clear ; sleep .2 ; done"
for /f "tokens=2" %%a in ('nslookup install.pi-hole.net 2^>nul ^| findstr /r "^[ ]*Address:.*[0-9]"') do set "IPN=%%a"
%GO% "rm -f /etc/resolv.conf ; echo nameserver 9.9.9.9 > /etc/resolv.conf ; mkdir -p /run/shm/gravity ; chmod 777 /run/shm/gravity ; curl -sSL https://install.pi-hole.net | bash /dev/stdin --unattended ; update-rc.d pihole-FTL defaults"

:: Unattended installs do not get a blocklist, so add the default one
%GO% "/.wsl1fix ; /opt/pihole/gravity.sh --addadlist '%BLOCKLIST%' ; pihole updateGravity"

:: FixUp: Debug log parsing on WSL1
%GO% "sed -i 's* -f 3* -f 4*g' /opt/pihole/piholeDebug.sh"
%GO% "sed -i 's*-I \"${PIHOLE_INTERFACE}\"* *g' /opt/pihole/piholeDebug.sh"
%GO% "hn=`hostname` ; echo cname=$hn.gravitysync,$hn > /etc/dnsmasq.d/05-pihole-custom-cname.conf"
%GO% "sed -i 's/#UseDNS no/UseDNS no/g' /etc/ssh/sshd_config ; sed -i 's*#Port 22*Port 5322*g' /etc/ssh/sshd_config ; sed -i 's*#PasswordAuthentication yes*PasswordAuthentication no*g' /etc/ssh/sshd_config"
%GO% "echo '<meta http-equiv=refresh content=0;url=/admin>' > /var/www/html/index.html"

:: ===========================================================================
:: GENERATE LAUNCHER SCRIPT
:: ===========================================================================
(
    ECHO @WSLCONFIG /T Pi-hole ^& @ECHO [Pi-Hole Launcher]
    ECHO @%GO% "cp /.ss /bin/ss ; apt clean all"
    ECHO @%GO% "sed -i '/<!-- Interfaces -->/,/<!-- Network -->/{ /<!-- Network -->/!d }' /var/www/html/admin/scripts/lua/sidebar.lp"
    ECHO @%GO% "sed -i '/dns.listeningMode/,/data-configkeys=/d'  /var/www/html/admin/settings-dns.lp"
    ECHO @%GO% "sed -i '/settings\/dhcp/,/<\/li>/d' /var/www/html/admin/scripts/lua/sidebar.lp"
    ECHO @%GO% "pihole-FTL --config dns.reply.host.IPv4 $(ip route get 9.9.9.9 | grep -oP 'src \K\S+') > /dev/null"
    ECHO @%GO% "pihole-FTL --config dns.reply.host.force4 true > /dev/null"
    ECHO @%GO% "pihole-FTL --config database.network.parseARPcache false > /dev/null"
    ECHO @%GO% "/.wsl1fix"
    ECHO @%GO% "rm -f /etc/resolv.conf ; echo 'nameserver 127.0.0.1' > /etc/resolv.conf ; mkdir -p /run/shm/gravity ; chown pihole:pihole /run/shm/gravity ; chmod 775 /run/shm/gravity ; for rc_service in /etc/rc2.d/S*; do [[ -e $rc_service ]] && $rc_service start ; done ; setsid /.wsl1net > /dev/null 2>&1 < /dev/null & sleep 3"
    ECHO @EXIT
) > "%INSTALL_DIR%\Pi-hole Launcher.cmd"

:: ===========================================================================
:: GENERATE MAINTENANCE SCRIPTS
:: ===========================================================================
(
    ECHO @WSLCONFIG /T Pi-hole
    ECHO @START /MIN "Pi-hole WSL1 Fix Monitor" %GO% "rm -f /tmp/done ; while [ ! -f /tmp/done ] ; do /.wsl1fix ; clear ; sleep .2 ; done"
    ECHO @%GO% "mkdir -p /run/shm/gravity ; chown pihole:pihole /run/shm/gravity ; chmod 775 /run/shm/gravity ; echo nameserver 9.9.9.9 > /etc/resolv.conf ; pihole repair ; touch /tmp/done"
    ECHO @%GO% "sed -i 's* -f 3* -f 4*g' /opt/pihole/piholeDebug.sh"
    ECHO @%GO% "sed -i 's*-I \"${PIHOLE_INTERFACE}\"* *g' /opt/pihole/piholeDebug.sh"
    ECHO @START /WAIT /MIN "Pi-hole Init" "%INSTALL_DIR%\Pi-hole Launcher.cmd"
    ECHO @START http://%%COMPUTERNAME%%:%PORT%/admin
) > "%INSTALL_DIR%\Pi-hole Repair.cmd"

ECHO @START http://%%COMPUTERNAME%%:%PORT%/admin > "%INSTALL_DIR%\Pi-hole Web Admin.cmd"

POWERSHELL.EXE -Command "(Get-Content -path '%INSTALL_DIR%\Pi-hole Repair.cmd' -Raw ) -replace 'repair','updatePihole 2>/dev/null'" > "%INSTALL_DIR%\Pi-hole System Update.cmd"

(
    ECHO @%GO% "/.wsl1fix ; mkdir -p /run/shm/gravity ; chown pihole:pihole /run/shm/gravity ; chmod 775 /run/shm/gravity ; echo nameserver 9.9.9.9 > /etc/resolv.conf ; pihole updateGravity ; echo ; read -p 'Hit [Enter] to close this window...'"
) > "%INSTALL_DIR%\Pi-hole Gravity Update.cmd"

:: ===========================================================================
:: FINAL CONFIG AND STARTUP
:: ===========================================================================
START /WAIT /MIN "Pi-hole Launcher" "%INSTALL_DIR%\Pi-hole Launcher.cmd"

(
    ECHO.Input Specifications:
    ECHO. 
    ECHO. Location: %INSTALL_DIR%
    ECHO.     Port: %PORT%
    ECHO.     Temp: %TEMP%
    ECHO.
) > "%INSTALL_DIR%\logs\Pi-hole install settings.log"
DIR "%INSTALL_DIR%" >> "%INSTALL_DIR%\logs\Pi-hole install settings.log"

:: Cleanup and Password
RD /S /Q "%INSTALL_DIR%\PH4WSL1"
%GO% "echo ; echo -n 'Pi-hole Web Admin, ' ; pihole setpassword"

:: Task Scheduler: start at boot without anyone signed in (S4U stores no password), also on battery
SET "TASK_TRG=%INSTALL_DIR%\Pi-hole Launcher.cmd"
ECHO.
POWERSHELL.EXE -NoProfile -Command "$ErrorActionPreference = 'Stop'; Register-ScheduledTask -Force -TaskName 'Pi-hole for Windows' -Action (New-ScheduledTaskAction -Execute '%TASK_TRG%') -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal (New-ScheduledTaskPrincipal -UserId '%WAI%' -LogonType S4U -RunLevel Highest) -Settings (New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries)" > NUL
IF ERRORLEVEL 1 (ECHO Unable to create the scheduled task, Pi-hole will not start with Windows.) ELSE (ECHO Pi-hole will start automatically with Windows.)
ECHO.
POPD
%GO% "echo Install complete!  Devices on your network reach this Pi-hole via IP $(ip route get 9.9.9.9 | grep -oP 'src \K\S+') ; echo ' '"
PAUSE
START http://%COMPUTERNAME%:%PORT%/admin
GOTO ENDSCRIPT

:: Returns errorlevel 0 if the Debian image exists and its SHA-256 is correct
:CHECKIMG
POWERSHELL.EXE -NoProfile -Command "if ((Get-FileHash -Algorithm SHA256 -LiteralPath '%TEMP%\%IMG_NAME%' -ErrorAction SilentlyContinue).Hash -eq '%IMG_SHA256%') { exit 0 } else { exit 1 }" >NUL 2>&1
EXIT /B %ERRORLEVEL%

:ENDSCRIPT
