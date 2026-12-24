# PH4WSL1.cmd &nbsp;· &nbsp;Pi-hole for Windows
<img alt="image" src="https://github.com/user-attachments/assets/641ac411-8f1c-4315-92dc-5e22987192ac" width="60%" height="60%" />
<p>&nbsp;</p>

`PH4WSL1.cmd` is an install script to help [Pi-hole](https://github.com/pi-hole) run semi-natively under Windows 10/11 and Server 2019/2022 by leveraging the Windows Subsystem for Linux, renamed later to WSL1.  Because WSL1 does not require a hypervisor and full Linux kernel it's the most lightweight way to run Pi-hole on Windows.  Pi-hole and associated Linux binaries are visible in Task Manager right alongside your Windows apps.

Pi-hole for Windows can be used to block ads and encrypt DNS queries for your local Windows PC or entire network.  If you use it to serve DNS for your entire network, it's **highly** recommended you install a second Pi-hole instance in case your Windows PCs need to reboot for any reason. 

 - Brief [walk-through video](https://youtu.be/keDtJwK65Dw) of the install process on YouTube

## Latest Updates for 2026-12-24

Fixes
 - Support Pi-hole Core 6.7 / FTL 6.9.1 on WSL1
 - Set file capabilities on pihole-FTL so it can bind port 53 without root
 - Fix DNS over TCP by listening on 127.0.0.1 and the host's IPv4 address. WSL1 cannot report which interface a TCP connection arrived on
 - Fix "disk I/O error" in gravity updates by cleaning a copy of the old database. WSL1 cannot shrink a file that FTL has memory-mapped
 - Fix gravity temp folder ownership
 - Remove a stale /tmp/done so fixes are applied on every update and repair

Changes
 - Add /.wsl1fix, which applies the WSL1 fixes at install, launch, gravity update, system update and repair
 - Seed pihole.toml instead of setupVars.conf, custom.list and the pihole-FTL --config calls at the end of the install
 - Let Unbound recover faster when it starts before the network is up
 - Verify the Debian image by SHA-256, reuse a valid earlier download and stop after 5 failed attempts

# Installation Instructions

<h4>Option 1: Download and run the installer</h4>
<ol>
  <li>Download the installer: <a href="https://github.com/DesktopECHO/Pi-Hole-for-WSL1/raw/master/PH4WSL1.cmd"><strong>PH4WSL1.cmd</strong></a></li>
  <li>Right-click the file and select <strong>"Run as Administrator."</strong></li>
</ol>

<h4>Option 2: One-Liner (Run from an elevated PowerShell console)</h4>
<pre><code>PowerShell -C "irm https://github.com/DesktopECHO/Pi-Hole-for-WSL1/raw/master/PH4WSL1.cmd -OutFile $env:TEMP\PH4WSL1.cmd; & $env:TEMP\PH4WSL1.cmd"</code></pre>

Download and configuration steps complete in 2-15 minutes, depending on your hardware and antivirus solution.  If Windows Defender is active the installation will take longer.  Some users have reported issues with [other antivirus products](https://github.com/DesktopECHO/Pi-Hole-for-WSL1/issues/14) during installation.

## This script performs the following steps:

1. Enable WSL1 and install a Debian-supplied image from [**salsa.debian.org**](https://salsa.debian.org/debian/WSL/-/raw/master/x64/install.tar.gz) 
2. Download the [**LxRunOffline**](https://github.com/DDoSolitary/LxRunOffline) distro manager and install Debian 13 (Trixie) in WSL1
3. Run the [official installer](https://github.com/pi-hole/pi-hole/#one-step-automated-install) from Pi-hole©
4. Create shim so Pi-hole gets the expected output from ``/bin/ss`` along with other fix-ups for WSL1 compatibility.
5. Add exceptions to Windows Firewall for DNS and the Pi-hole admin page.
6. Create a Scheduled Task to automatically run Pi-hole at Windows startup.

# Differences/limitations compared with upstream:

  - DHCP Server is not supported and is disabled in the Pi-hole Web UI.
  - Clients do not auto-disover in the `Clients` tab, but the clients/groups functionality _does_ work.  If you decide to leverage clients/groups you'll need to enter your clients manually.
  - By default, `PH4WSL1.cmd` is set to listen on _*all*_ interfaces.  The `interfaces` tab and related options have been removed as a result.  If you want to limit Pi-hole's visability, use Windows Firewall rules instead. 
  
# Additional Info

  * IPv6 DNS now works in addition to IPv4.

  * Default location for Pi-hole install is `C:\Program Files\Pi-hole`.  This folder contains utilities to update or modify your Pi-hole:
     - `Pi-hole System Update`    🠞  [_pihole -up_](https://docs.pi-hole.net/core/pihole-command/#update)
     - `Pi-hole Configuration`    🠞  [_pihole -r_](https://docs.pi-hole.net/core/pihole-command/#reconfigure)
     - `Pi-hole Gravity Update`  🠞  [_pihole updateGravity_](https://docs.pi-hole.net/core/pihole-command/#gravity)

* To completely uninstall Pi-Hole, open the Pi-hole install folder in Windows Explorer.  Right-click ``Pi-hole Uninstall.cmd`` and click **Run As Administrator.**  If you are uninstalling or reinstalling and need to retain your Pi-hole's configuration, export it first via the Pi-hole [Teleport](https://docs.pi-hole.net/core/pihole-command/?h=teleport#teleport) feature located in the web interface. 

# Screenshots

## Installer run
![image](https://user-images.githubusercontent.com/33142753/193498416-41fea4c2-ef62-4286-8b20-aaba77e03720.png)


## Install Complete

![Install Complete](https://user-images.githubusercontent.com/33142753/101309494-f4151d00-3822-11eb-8521-66a96279add0.PNG)


## Install Folder Contents

![Install Folder](https://user-images.githubusercontent.com/33142753/222502018-d4b57881-3a37-4d5b-b7d5-5d3d1cf576b9.png)

## Note
There is no endorsement or partnership between this page and [**Pi-hole© LLC**](https://pi-hole.net).  They deserve [your support](https://pi-hole.net/donate/) if you find this useful.
