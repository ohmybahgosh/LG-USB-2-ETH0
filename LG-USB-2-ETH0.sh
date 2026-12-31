#!/bin/sh

###############################################################################
# LG-USB-2-ETH0                                                               #
# Makes a USB Ethernet adapter the TV's eth0 on rooted LG webOS TVs           #
# Author: OhMyBahGosh                                                         #
# https://github.com/ohmybahgosh/LG-USB-2-ETH0                                #
# Copyright (c) 2025-2026 OhMyBahGosh.  MIT License, see LICENSE.             #
# SPDX-License-Identifier: MIT                                                #
###############################################################################
#
# Usage: sh LG-USB-2-ETH0.sh [command] [options]
#        Run with no arguments for the menu, or with --help for everything.

VERSION="2.13.5"

# === Color Codes ===
# Off when the output isn't a terminal (logs, pasted reports) or NO_COLOR is set
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    CYAN='\033[0;36m'
    NC='\033[0m'
else
    RED='' GREEN='' YELLOW='' CYAN='' NC=''
fi

# === Paths ===
# LGU2E_ROOT and LGU2E_SYSFS are for testing only. Leave them unset on the TV.
INIT_DIR="${LGU2E_ROOT}/var/lib/webosbrew/init.d"
# Same name as v1, so upgrading replaces the old hook
HOOK="$INIT_DIR/S01fix-eth"
# A disabled hook is kept outside init.d. The Homebrew Channel starts init.d
# with run-parts, and busybox run-parts still runs names like *.disabled.
DISABLED_HOOK="${LGU2E_ROOT}/var/lib/webosbrew/S01fix-eth.disabled"
# Where v1 put a disabled hook (inside init.d, so it may have kept running)
OLD_DISABLED_HOOK="$INIT_DIR/S01fix-eth.disabled"
# Settings for the boot hook. The hook itself is a symlink to this script.
CONF="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.conf"
# Small log kept with the Homebrew Channel's files, as its guidelines ask
LOG_FILE="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.log"
# Per-boot state (RAM): background job PID, takeover tries, live-switch output,
# and downloads between their checksum check and their use.  Its own folder
# that only root can write (private_dir), not /tmp itself, where any app on
# the TV could put a file in the way or swap one after the check.
RUN_DIR="${LGU2E_ROOT}/tmp/lg-usb-2-eth0"
# Where 2.11.16 and older kept them, for stopping a job one of those started
OLD_RUN_DIR="${LGU2E_ROOT}/tmp"
PID_FILE="$RUN_DIR/lg-usb-2-eth0.pid"
# --wifi-wake's standby follower, and the luna-send it reads
WAKE_PID_FILE="$RUN_DIR/lg-usb-2-eth0.wake.pid"
# Where a copy of the script lives when it isn't run from the TV app
SCRIPT_HOME="${LGU2E_ROOT}/home/root/lg-usb-2-eth0"
OS_INFO="${LGU2E_ROOT}/var/run/nyx/os_info.json"
HBC_DIR="/media/developer/apps/usr/palm/services/org.webosbrew.hbchannel.service"
MARKER="Managed by LG-USB-2-ETH0"
# Where get-driver keeps downloaded driver modules (persistent storage)
DRIVER_DIR="${LGU2E_ROOT}/home/root/lg-usb-2-eth0/drivers"
# test-driver: drivers this project built from LG's kernel source that
# haven't run on a TV yet, kept in the mirror's experimental folder at a
# fixed commit.  test-driver only ever loads one until the next restart.
# How the test went is kept across a restart, so a test that froze the TV
# is still reported.
EXPERIMENTAL_URL="https://raw.githubusercontent.com/ohmybahgosh/lg-webos-usb-drivers/5161f01c67f9afdeb4545b8967b449ad3dfad84f/experimental"
DRVTEST_FILE="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.drvtest"
DRVTEST_FORM="https://github.com/ohmybahgosh/LG-USB-2-ETH0/issues/new?template=driver-test.yml"
# DonZoomik's own boot hook for r8152_oot, which does the same job as --module
AUTOBIND_HOOK="$INIT_DIR/90-r8152-oot"
# Updates: the latest GitHub release, and the Homebrew Channel repo that
# also serves the TV app.  The Homebrew Channel keeps its settings (the
# repos you added) in its web storage.
APP_ID="org.ohmybahgosh.lgusb2eth0"
RELEASES="${LGU2E_RELEASES:-https://github.com/ohmybahgosh/LG-USB-2-ETH0/releases}"
# Every release's SHA256SUMS is signed with this key (RSA 3072), whose
# private half never leaves the maintainer's computer, so an update is only
# installed when its checksums were signed there, not just published on
# GitHub.  Also in release-signing-key.pub.  LGU2E_RELEASE_PUBKEY (files,
# space-separated) is for testing only.
RELEASE_PUBKEY='-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAyK541GW+mCR+BVxNIDGR
m+lwsRpEsWdhJnoqMOa7RmylmSkxGPtB6uN0DAiZnYfbG5CWLJyp3Pk21PPply9i
javzAlz9+D08z14Js9jcBIb8r/WzGec+t5Ccl0C8oDgnfxss4m7G9fz/skWPwAh7
pckmITHnCxnhXknjvObgCDwLZi2YeBliuwOIyuMx/KhQZI5GUqn4hvu0OLm17ZQt
iREyXE6Wvwo+fc9z+my7+lxvDrDssgU7jKvqTmIV1j+idRVlR2rhRIA/f9QFTM9/
yxLcF2HQtFtN3mIm673wpNfJCdirqcxTFsFqC5BtWjlmc7vq27tADDdZsOEvceXc
9TuD9B5jR62e3vmbFuJ6OClcONDzxsDXYCj8/GYIxzeRAKjHsjlOCTQLmWg6GVND
Yw4aNkw3F4+jJTCVTlDzbirJHRLsVoM4qU2S716hMyhfIfzLhyFgJYJPwjoE0Xdn
/XtE863h8EgvWX0kenozo0N+0KNGU8TviWcX9hV4HjQnAgMBAAE=
-----END PUBLIC KEY-----'
# The backup key (release-signing-key-backup.pub), whose private half is kept
# offline.  A signature from it is accepted too, so if the main key is ever
# lost, a release signed with the backup can bring in a new main key and
# TVs keep updating
RELEASE_PUBKEY_BACKUP='-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAtSKJE2q7Og/90gDjFD5X
hwPI+Uj1RT6tCtnWPdu8X99/4G3HDTmgs/1B3+dhDCgGRTcgeNfhNaZpQSiwI5j4
W0yIzbLE52QUdhcdAHuuw9W6BlpLwfFS4jvP8zgqts3N5ySdppvNXHeJquOGgJxv
czcj+Q674qipMAbMlPL2J9S01+bPeAvG4tL++w33bF2ANTr35rKlI7MkkwVjQj0T
Kjlwp99fUhGBk/YZf2haGYRKffZ6OG6aSiAIoPDDmNOHGM7+IM3lfVRXcDkcxnrl
2AXo2kW5EOgbuLhEi17Jfzwh6h35ufDgt27GeR4cOHnntQGXUIc64xhwWv4Op1Tp
tkSWfYcTm/y8sU171SFtKRKjufKu9Yp/P3iCLOa3hVR0D4klaJ0qLmPR4Z1T233j
diOEiDcuV6t1QW85O2KgYWYfB9NXcbk8TAswAOYIafR1b1d41OsMHed2svo0+Hve
zZ0zQ5JVx4qGhCDRIbNoPPWDRZptmUz+Ve1+2uWwOtjlAgMBAAE=
-----END PUBLIC KEY-----'
REPO_URL="https://ohmybahgosh.dev/repo"
HBC_STORAGE="${LGU2E_ROOT}/var/lib/wam/Default/Local Storage/leveldb"
# Kept while --wifi-fallback has turned Wi-Fi on, so it's turned off again
# once the cable works, even after a reboot in between
WIFI_MARK="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.wifi"
# Kept while --wifi-wake has disconnected the adapter's network session for
# standby: "usb-service wifi-service", so it's connected again on wake, or
# at the next boot after a power cut
WAKE_MARK="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.wake"
# The last speed tests, kept across reboots: "time down up ping interface
# driver kernel", newest last
SPEED_HIST="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.speeds"
# --block-updates: what webOS's own update switch was before it was turned
# off, so turning the option off puts it back
UPD_MARK="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.updates"
# --block-updates: what the block has caught, kept across reboots
# ("tries=", "last=", "found=", "fixed=", "fixedWhat="), and the firewall
# rule's packet count this boot
# --block-updates: what webOS's automatic updates setting was before it was
# turned off ("on" or "off"), so turning the option off puts it back
# shellcheck disable=SC2034 # used by updates_block, in CORE
UPD_AUTO_MARK="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.autoupdate"
# shellcheck disable=SC2034 # used by upd_watch, in CORE
UPD_STATS="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.blocked"
# shellcheck disable=SC2034 # used by upd_watch, in CORE
UPD_HITS="$RUN_DIR/lg-usb-2-eth0.updhits"
# The cable link coming and going, kept across reboots: "time kind detail",
# newest last
# shellcheck disable=SC2034 # used by link_event, in CORE
LINK_LOG="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.links"
HOSTS_FILE="${LGU2E_HOSTS:-/etc/hosts}"
# --ipv6-off: each interface's IPv6 switch, and the values it had before
# they were turned off, so turning the option off puts them back.  The
# switches reset at every restart, so the values are kept in RUN_DIR.
# shellcheck disable=SC2034 # used by ipv6_off, in CORE
IPV6_CONF="${LGU2E_ROOT}/proc/sys/net/ipv6/conf"
IPV6_MARK="$RUN_DIR/lg-usb-2-eth0.ipv6"
# shellcheck disable=SC2034 # used by updates_block, in CORE
SWUPDATE_DIR="${LGU2E_ROOT}/mnt/lg/cmn_data/swupdate"
# Where webOS's updater keeps flag files that pick its update server
# (.nsuServerTypeSDP, Origin, Test or Network).  Every one goes to a server
# the block covers: SDP and Origin to snu.lge.com, Test to snu-dev.lge.com,
# Network straight to the IP the firewall rule blocks.  The updater makes
# the SDP one itself, so they're only listed in the report.
# shellcheck disable=SC2034 # used by upd_server_switch, in CORE
UPD_FLAG_DIR="${LGU2E_ROOT}/mnt/lg/cmn_data/update"
# --block-updates' phone app block: the TV's second-screen gateway (what
# LG's phone apps talk to) reads which update calls it offers from this
# file when it starts.  The block puts a copy with only the read-only calls
# over it (a bind mount, gone at the next restart, when the boot hook puts
# it back before the gateway starts).  The mark says when it went in: boot
# (the gateway uses it) or now (from the next TV start).
# shellcheck disable=SC2034 # used by phone_block, in CORE
SSG_IF="${LGU2E_ROOT}/usr/palm/services/com.webos.service.secondscreen.gateway/interfaces/com.webos.service.update.interface"
# shellcheck disable=SC2034 # used by phone_block, in CORE
SSG_COPY="$RUN_DIR/lg-usb-2-eth0.update.interface"
# shellcheck disable=SC2034 # used by phone_block, in CORE
SSG_MARK="$RUN_DIR/lg-usb-2-eth0.phone"
# The updater's working files: a check or download (nsu-running), an update
# under way, and a USB update someone started on purpose
# shellcheck disable=SC2034 # used by dl_guard, in CORE
NSU_RUNNING="${LGU2E_ROOT}/tmp/nsu-running"
# shellcheck disable=SC2034 # used by dl_guard, in CORE
USB_RUNNING="${LGU2E_ROOT}/tmp/usbupdate-running"
# shellcheck disable=SC2034 # used by dl_guard, in CORE
UPD_INPROG="${LGU2E_ROOT}/mnt/lg/cmn_data/.UpdateIsInprogress"
# shellcheck disable=SC2034 # used by dl_guard, in CORE
GUARD_SEEN="$RUN_DIR/lg-usb-2-eth0.guard"

# === Defaults (install options) ===
ASSUME_YES=0
APPLY_NOW=0
PIN_MAC=""
WAIT_SECS=120
PARK_NAME="eth2"
MODULE=""
DRIVER=""
# SHA-256 of the module file, saved at install and checked before every load
MODULE_SHA=""
WATCH=0
WIFI_FALLBACK=0
WIFI_WAKE=0
BLOCK_UPDATES=0
IPV6_OFF=0
EEE_OFF=0
# Hide webOS's own "Wired Connection" toast that pops when the adapter comes
# up as eth0 (the Settings app shows it on every quick-start boot).  Off by
# default; see hide_wired_toast.
HIDE_WIRED_TOAST=0
BLOCK_RS=0
# With --block-updates: also stop phone apps starting an update, and stop a
# firmware download that starts anyway.  On unless turned off.
BLOCK_PHONE=1
STOP_DL=1
# The TV app's language (en or ru), for the messages the boot hook shows on
# the TV screen.  The app hands it over (LGU2E_APP_LANG) and it's saved with
# the settings, since the hook runs at boot without the app.
UI_LANG=en
# Which options were given on the command line. Anything not given keeps its
# current setting when 'install' is run again.
SET_MAC=0 SET_WAIT=0 SET_MODULE=0 SET_WATCH=0 SET_WIFI=0 SET_WAKE=0 SET_BLOCK=0 SET_RTK=0 SET_V6=0 SET_EEE=0 SET_HWT=0 SET_RS=0 SET_PHONE=0 SET_GUARD=0
JSON=0
PHASE=""
SERVER_ARG=""
CHECK_ONLY=0
DRIVER_FILE=""
LAST=0
NO_WAIT=0

# === Helper Functions ===
log() { printf '%b%s%b\n' "$1" "$2" "$NC"; }
error_exit() { log "$RED" "[ERROR] $1"; exit 1; }
success() { log "$GREEN" "[SUCCESS] $1"; }
warn() { log "$YELLOW" "[WARNING] $1"; }
info() { log "$CYAN" "[INFO] $1"; }
# Read one answer into ANSWER. Uses the terminal even when the script is
# piped in (wget -O- ... | sh), and fails when there is no terminal at all.
read_answer() {
    ANSWER=""
    printf '%b%s%b' "$YELLOW" "$1" "$NC"
    if [ -t 0 ]; then
        read -r ANSWER
    elif ( : < /dev/tty ) 2>/dev/null; then
        read -r ANSWER < /dev/tty
    else
        echo
        return 1
    fi
}
confirm() {
    [ "$ASSUME_YES" = 1 ] && return 0
    if ! read_answer "$1 [y/N]: "; then
        warn "No terminal to answer on. Add -y to answer yes."
        return 1
    fi
    [ "$ANSWER" = "y" ] || [ "$ANSWER" = "Y" ]
}

usage() {
    cat <<EOF
LG-USB-2-ETH0 v$VERSION: make a USB Ethernet adapter the TV's eth0

Usage: sh LG-USB-2-ETH0.sh [command] [options]

Commands (no command opens the menu):
  install     Add the boot hook that swaps the adapter in at every boot
  uninstall   Remove the boot hook (add --now to also swap back right away)
  enable      Turn a disabled boot hook back on
  disable     Keep the boot hook but stop it running at boot
  apply       Swap the adapter in now, without touching the boot hook
  revert      Give eth0 back to the built-in port now
  status      Show the hook, the network interfaces and any problems
  doctor      Same as status
  report      Print a short report to paste into a GitHub issue
  diagnose    Gather the report, the recent USB and Ethernet kernel log
              and a connection check in one, for sharing when something's
              wrong (MAC addresses hidden)
  update      Check for a newer release and install it.  With --check,
              only say whether there is one
  speedtest   Measure latency, download and upload speed through the TV's
              current connection.  Auto uses Cloudflare's nearest server,
              or the closest other one where Cloudflare is blocked
  speed-server
              List the speed test servers and how far each is, or choose
              one: speed-server auto, cloudflare, a number from the list,
              or the URL of your own LibreSpeed server
  netinfo     Show eth0's network details (address, router, DNS, MAC, MTU)
              and its link health (drops, errors, how long it's been up)
  traffic     Show how fast data is going in and out of each connection
              right now, over one second
  netcheck    Check the connection step by step: cable, address, router,
              DNS, internet, and that blocked LG servers stay blocked
  get-driver  Download a better driver module known to work on this exact
              kernel, if there is one, and check its checksum. With
              --file PATH, check and use a copy you downloaded yourself
  test-driver Try a new, not yet tested driver built for this exact
              kernel, if there is one: download and check it, load it
              until the next restart, move the adapter to it, and show a
              report to send.  With --last, show the last test's report
  app-access  webOS 26 only, if the TV app says it can't reach the TV as
              root: let the app use the Homebrew Channel again.  Changes
              only the app's own permissions, and only when you run it
  version     Print the version

Options:
  -y, --yes          Answer yes to every question
  --now              With install or uninstall, also swap right away
  --mac MAC          Only ever promote the adapter with this MAC address
  --wait SECONDS     How long the boot hook waits for the adapter (default 120)
  --module FILE.ko   Load this driver module at boot, and move the adapter
                     from the generic cdc_ncm driver over to it
  --watch            Keep watching after boot: swap the adapter in when it is
                     plugged in, and give eth0 back when it is unplugged
  --wifi-fallback    Turn Wi-Fi on if eth0 loses its cable link for a minute,
                     and off again once the cable works.  Only when Wi-Fi was
                     off, and only Wi-Fi networks the TV already knows
  --wifi-wake        Keep Wake on LAN over Wi-Fi working in standby: just
                     before standby, disconnect only the adapter's network
                     session (it stays plugged in), so the TV keeps Wi-Fi
                     ready for wake, and connect it again on wake.  Turns
                     Wi-Fi on and joins the saved network if webOS left it
                     off, and keeps the adapter ahead of Wi-Fi.  Only when
                     Turn on via Wi-Fi is on
  --block-updates    Block firmware updates more thoroughly, on top of the
                     Homebrew Channel's own block: turn webOS's update check
                     off, block the update servers it misses, and the one
                     it reaches by IP, and turn webOS's automatic updates
                     off.  Updates can remove root for good.  After boot it
                     checks every 10 minutes that nothing undid it, and
                     counts what it caught
  --no-block-phone-updates
                     With --block-updates, phone apps (LG ThinQ) can't start
                     a firmware update either: the TV's phone gateway
                     stops offering the update call, from the next TV
                     start.  Casting and the phone remote keep working.
                     On unless turned off with this
  --no-stop-downloads
                     With --block-updates, a firmware download that starts
                     anyway is cancelled (checked every 30 seconds, only
                     while the updater is busy; an install or a USB update
                     is left alone).  On unless turned off with this
  --block-remote-support
                     Also block LG Remote Support, off by default: during a
                     remote support session, LG can push a firmware update
                     that skips the update check.  While it's on, LG
                     support can't connect to the TV
  --ipv6-off         Turn IPv6 off on the TV, for networks that hand out
                     IPv6 but don't carry it: there, every new connection
                     waits about 200 ms before it falls back to IPv4 (the
                     speed test says when).  Starts now and at every boot
  --eee-off          Turn off Energy Efficient Ethernet on the adapter, a
                     common cause of a link that drops for a few seconds.
                     Needs ethtool (opkg install ethtool, with Entware)
  --hide-wired-toast Hide webOS's own "Wired Connection" toast that pops
                     when the adapter comes up as eth0, on every quick-start
                     boot (and on reconnects).  Off by default
  --no-realtek-mode  Don't switch Realtek adapters to their Realtek mode.
                     By default, a Realtek RTL8152 or RTL8153 adapter that
                     the kernel left on the generic driver is switched over
                     to the kernel's own r8152, when it has one
  --no-watch, --no-module, --no-mac, --no-wifi-fallback, --no-wifi-wake,
  --no-block-updates, --no-ipv6-off, --no-eee-off, --no-hide-wired-toast,
  --no-block-remote-support
                     Turn that setting off again (--realtek-mode,
                     --block-phone-updates and --stop-downloads turn
                     theirs back on)
  --json             With status, speedtest, netinfo, traffic or netcheck:
                     machine-readable output, used by the TV app
  --phase PHASE      With speedtest: run only ping, down or up
  --check            With update: only check, don't install

Running 'install' again keeps every setting you don't change.
  -h, --help         Show this help
EOF
}

# === Core ===
# Everything in CORE is also written into the boot hook, so the hook works
# on its own and needs nothing else from this script.
CORE=$(cat <<'CORE_EOF'
# LGU2E_SYSFS only exists so the script can be tested against a fake /sys
NET=${LGU2E_SYSFS:-/sys}/class/net
USB_DEVS=${LGU2E_SYSFS:-/sys}/bus/usb/devices
SYS_MODULES=${LGU2E_SYSFS:-/sys}/module
USB_DRIVERS=${LGU2E_SYSFS:-/sys}/bus/usb/drivers
# Seconds to let a new adapter settle, and between checks in --watch mode
SETTLE_SECS=${LGU2E_SETTLE:-3}
WATCH_EVERY=${LGU2E_WATCH_EVERY:-5}
# After eth0 loses its link with the TV on: seconds to check every second
# for the adapter coming back on a generic driver (it dropped off USB), so
# it's moved to the faster driver before webOS connects it
QUICK_SECS=${LGU2E_QUICK_SECS:-8}
# --wifi-fallback: seconds without a cable link before Wi-Fi goes on, and
# seconds of a working link before it goes off again
WIFI_GRACE=${LGU2E_WIFI_GRACE:-60}
WIFI_BACK_SECS=${LGU2E_WIFI_BACK:-30}
# --watch: seconds eth0 (the adapter) can keep sending with nothing coming
# back, cable link up, before it counts as hung and is re-plugged in
# software, and seconds before that's done again
HANG_SECS=${LGU2E_HANG_SECS:-60}
HANG_EVERY=${LGU2E_HANG_EVERY:-1800}
# --block-updates: seconds between checks that the block is still in place
UPD_EVERY=${LGU2E_UPD_EVERY:-600}
# How often the download guard looks whether the updater is busy (a file
# check; it only asks the updater when one of its working files is there)
GUARD_EVERY=${LGU2E_GUARD_EVERY:-30}
# How often the background job looks whether a blocked server's hosts line
# is gone (one read of /etc/hosts), and at least how long between the fixes
# that starts.  Another tool can mount its own table over /etc/hosts after
# the block added its lines (Glasshouse's ad block does at boot), hiding
# them until the full check every UPD_EVERY seconds.
HOSTS_EVERY=${LGU2E_HOSTS_EVERY:-30}
HOSTS_FIX_MIN=${LGU2E_HOSTS_FIX_MIN:-120}
# Seconds between the checks that the app is really gone (see app_removed)
APP_GONE_SECS=${LGU2E_APP_GONE_SECS:-20}
# How often the background job looks whether the app is still there
APP_CHECK_EVERY=${LGU2E_APP_CHECK_EVERY:-30}
# --wifi-wake: tries to connect the adapter again on wake, seconds apart
WAKE_TRIES=${LGU2E_WAKE_TRIES:-10}
WAKE_RETRY_SECS=${LGU2E_WAKE_RETRY_SECS:-3}
# and seconds each try waits for an address once it's connected
WAKE_ADDR_SECS=${LGU2E_WAKE_ADDR_SECS:-10}
# Seconds the adapter gets to have an address once it's eth0, before checking
# it, not Wi-Fi, has the TV's connection
ADDR_SECS=${LGU2E_ADDR_SECS:-20}
# and seconds between checks that the adapter is still first, ahead of Wi-Fi
WAKE_KEEP_SECS=${LGU2E_WAKE_KEEP_SECS:-10}
# and seconds an adapter goes without an address from the router before it
# asks again (then at most every 5 times as long)
WAKE_DHCP_SECS=${LGU2E_WAKE_DHCP_SECS:-60}
# After standby: seconds to let webOS bring the network back up before the
# adapter moves to the faster driver, and to wait for it to reconnect after
NET_SETTLE=${LGU2E_NET_SETTLE:-30}
NET_CHECK=${LGU2E_NET_CHECK:-30}
# Realtek mode (on unless --no-realtek-mode): switch a Realtek adapter the
# kernel left in its standard NCM or ECM mode to its Realtek mode, so the
# kernel's own r8152 takes it.  How the last try went is kept for status.
REALTEK_MODE=${REALTEK_MODE:-${LGU2E_REALTEK_MODE:-1}}
REALTEK_STATE=${RUN_DIR:-/tmp}/lg-usb-2-eth0.realtek

sysval() { [ -r "$1" ] && IFS= read -r _v < "$1" 2>/dev/null && printf '%s\n' "$_v"; }

is_wifi() { [ -d "$NET/$1/wireless" ] || [ -e "$NET/$1/phy80211" ]; }

nic_driver() {
    _l=$(readlink "$NET/$1/device/driver" 2>/dev/null) || return 0
    _l=${_l##*/}
    # Some Wi-Fi modules hang off the USB device itself, whose driver is just
    # "usb". The real driver is on one of its interfaces. Combo chips also
    # have Bluetooth, audio or HID interfaces, so skip those.
    if [ "$_l" = usb ]; then
        for _d in "$NET/$1/device"/*:*/driver; do
            [ -e "$_d" ] || continue
            _x=$(readlink "$_d")
            case "${_x##*/}" in bt*|*bluetooth*|usbhid|snd-usb-audio|uvcvideo) continue ;; esac
            _l=${_x##*/}
            break
        done
    fi
    echo "$_l"
}

# The cable link's duplex, or nothing when the driver can't tell.  usbnet's
# CDC drivers (cdc_ncm, cdc_ether) fill in the speed but never the duplex,
# so the kernel reads its unset value as "half" for every adapter on them.
nic_duplex() {
    _du=$(sysval "$NET/$1/duplex" 2>/dev/null) || return 0
    case "$(nic_driver "$1")" in cdc_ncm|cdc_ether) [ "$_du" = half ] && return 0 ;; esac
    printf '%s\n' "$_du"
}

nic_mac() { sysval "$NET/$1/address" | tr 'A-F' 'a-f'; }

# True for a real wired network device that hangs off the USB bus.
# Wi-Fi is excluded on purpose: many LG Wi-Fi modules are USB devices too.
# Phone tethering and modem drivers are excluded as well.
is_usb_nic() {
    [ -e "$NET/$1/device" ] || return 1
    [ "$(sysval "$NET/$1/type")" = 1 ] || return 1
    is_wifi "$1" && return 1
    case "$(nic_driver "$1")" in rndis_host|ipheth|cdc_mbim|qmi_wwan) return 1 ;; esac
    [ -r "$NET/$1/device/../idVendor" ] && return 0
    case "$(readlink "$NET/$1/device/subsystem" 2>/dev/null)" in */usb) return 0 ;; esac
    return 1
}

# True for the TV's own wired port (a device-backed, non-USB, non-Wi-Fi NIC).
# On some Realtek-chip TVs (a 2020 UN7300 on webOS 5) LG's own driver
# registers it with no parent device, so it shows up as a virtual ethN.  That
# counts too, unless it's a bridge, bond or tunnel.
is_builtin_nic() {
    [ "$(sysval "$NET/$1/type")" = 1 ] || return 1
    is_wifi "$1" && return 1
    if [ ! -e "$NET/$1/device" ]; then
        case "$1" in eth[0-9]*) ;; *) return 1 ;; esac
        [ -e "$NET/$1/bridge" ] || [ -e "$NET/$1/bonding" ] || [ -e "$NET/$1/tun_flags" ] && return 1
        return 0
    fi
    is_usb_nic "$1" && return 1
    return 0
}

# The USB adapter to promote: the pinned MAC if one is set, otherwise the
# first USB NIC with a cable in, otherwise the first USB NIC at all.
find_usb_nic() {
    _first=""
    for _p in "$NET"/*; do
        _n=${_p##*/}
        is_usb_nic "$_n" || continue
        if [ -n "$PIN_MAC" ]; then
            [ "$(nic_mac "$_n")" = "$PIN_MAC" ] && { echo "$_n"; return 0; }
            continue
        fi
        [ "$(sysval "$_p/carrier" 2>/dev/null)" = 1 ] && { echo "$_n"; return 0; }
        [ -n "$_first" ] || _first=$_n
    done
    [ -n "$_first" ] && echo "$_first"
    return 0
}

# The built-in port, wherever it is right now (eth0, or parked as ethN)
find_builtin_nic() {
    is_builtin_nic eth0 && { echo eth0; return 0; }
    for _p in "$NET"/eth*; do
        _n=${_p##*/}
        is_builtin_nic "$_n" && { echo "$_n"; return 0; }
    done
    return 0
}

free_eth_name() {
    [ -e "$NET/$1" ] || { echo "$1"; return 0; }
    for _i in 1 2 3 4 5 6 7 8 9; do
        [ -e "$NET/eth$_i" ] || { echo "eth$_i"; return 0; }
    done
    return 1
}

# Rename an interface. It has to be down first, and webOS's connection manager
# sometimes brings it straight back up ("Device or resource busy"), so retry.
rename_if() {
    _try=1
    while :; do
        _err=""
        if ip link set dev "$1" down 2>/dev/null && _err=$(ip link set dev "$1" name "$2" 2>&1); then
            return 0
        fi
        [ "$_try" -ge 3 ] && break
        _try=$((_try + 1))
        sleep 1
    done
    echo "Renaming $1 to $2 failed after 3 tries${_err:+: $_err}"
    return 1
}

# Make the USB adapter eth0 and park the built-in port under another name.
# Puts the old names back if a step fails, so the TV never ends up with the
# built-in port renamed and nothing called eth0.
swap_in() {
    _usb=$(find_usb_nic)
    if [ -z "$_usb" ]; then
        echo "No USB Ethernet adapter found${PIN_MAC:+ with MAC $PIN_MAC}. Nothing changed."
        return 2
    fi
    if [ "$_usb" = eth0 ]; then
        echo "The USB adapter is already eth0. Nothing to do."
        return 0
    fi
    if [ -e "$NET/eth0" ] && ! is_builtin_nic eth0; then
        echo "eth0 is not the built-in port, so it is left alone. Nothing changed."
        return 1
    fi
    _park=""
    if [ -e "$NET/eth0" ]; then
        _park=$(free_eth_name "${PARK_NAME:-eth2}") || { echo "No free ethN name to park the built-in port."; return 1; }
        echo "Built-in eth0 -> $_park"
        if ! rename_if eth0 "$_park"; then
            ip link set dev eth0 up 2>/dev/null
            echo "Could not rename the built-in port. Nothing changed."
            return 1
        fi
    fi
    echo "USB $_usb ($(nic_driver "$_usb")) -> eth0"
    if ! rename_if "$_usb" eth0; then
        echo "Could not rename $_usb. Putting the old names back."
        ip link set dev "$_usb" up 2>/dev/null
        if [ -n "$_park" ]; then
            ip link set dev "$_park" name eth0 2>/dev/null
            ip link set dev eth0 up 2>/dev/null
        fi
        return 1
    fi
    link_up eth0
    [ -n "$_park" ] && ip link set dev "$_park" up
    echo "Done: the USB adapter is eth0${_park:+, the built-in port is $_park}."
    arp_strict
    return 0
}

# With Wi-Fi connected too (Wi-Fi wake keeps it on), both connections are on
# the same network.  Linux answers the router's "who has this address" from
# either one, so the router can send eth0's traffic to the Wi-Fi radio.  The
# TV's DNS relay only listens for answers on eth0, so every lookup times
# out.  This makes each connection answer only for its own address, and
# tells the router eth0's address belongs to the adapter.  The old values
# are kept in RUN_DIR, like the IPv6 ones, since they reset at every restart.
# Here in CORE, since the background job that swaps runs only CORE.
ARP_CONF="${LGU2E_ROOT}/proc/sys/net/ipv4/conf/all"
ARP_MARK="$RUN_DIR/lg-usb-2-eth0.arp"
arp_strict() {
    [ -f "$ARP_CONF/arp_ignore" ] || return 0
    _ai=""; _aa=""
    { read -r _ai < "$ARP_CONF/arp_ignore"; read -r _aa < "$ARP_CONF/arp_announce"; } 2>/dev/null
    if [ ! -f "$ARP_MARK" ] && { [ "$_ai" != 1 ] || [ "$_aa" != 2 ]; }; then
        mkdir -p "${ARP_MARK%/*}" 2>/dev/null
        echo "${_ai:-0} ${_aa:-0}" > "$ARP_MARK"
    fi
    echo 1 > "$ARP_CONF/arp_ignore" 2>/dev/null
    echo 2 > "$ARP_CONF/arp_announce" 2>/dev/null
    _a4=$(ip -4 -o addr show dev eth0 2>/dev/null | awk '{print $4; exit}')
    _a4=${_a4%/*}
    [ -n "$_a4" ] && command -v arping >/dev/null 2>&1 &&
        arping -U -c 2 -I eth0 -s "$_a4" "$_a4" >/dev/null 2>&1
    return 0
}
# Put ARP back how it was
arp_restore() {
    [ -f "$ARP_MARK" ] || return 0
    read -r _ai _aa < "$ARP_MARK"
    case "$_ai" in [0-8]) echo "$_ai" > "$ARP_CONF/arp_ignore" 2>/dev/null ;; esac
    case "$_aa" in [0-2]) echo "$_aa" > "$ARP_CONF/arp_announce" 2>/dev/null ;; esac
    rm -f "$ARP_MARK"
    return 0
}

# Give eth0 back to the built-in port, and the adapter the first free ethN
swap_out() {
    _bi=$(find_builtin_nic)
    if [ -z "$_bi" ]; then
        echo "No built-in wired port found. Nothing changed."
        return 2
    fi
    if [ "$_bi" = eth0 ]; then
        echo "The built-in port is already eth0. Nothing to do."
        return 0
    fi
    _tmp=""
    if [ -e "$NET/eth0" ]; then
        if ! rename_if eth0 ethusbtmp; then
            ip link set dev eth0 up 2>/dev/null
            echo "Could not rename eth0. Nothing changed."
            return 1
        fi
        _tmp=ethusbtmp
    fi
    echo "Built-in $_bi -> eth0"
    if ! rename_if "$_bi" eth0; then
        echo "Could not rename $_bi. Putting the old names back."
        ip link set dev "$_bi" up 2>/dev/null
        if [ -n "$_tmp" ]; then
            ip link set dev "$_tmp" name eth0 2>/dev/null
            ip link set dev eth0 up 2>/dev/null
        fi
        return 1
    fi
    ip link set dev eth0 up
    if [ -n "$_tmp" ]; then
        _new=$(free_eth_name eth1) || _new=ethusb
        ip link set dev "$_tmp" name "$_new" && ip link set dev "$_new" up
        echo "USB adapter -> $_new"
    fi
    echo "Done: the built-in port is eth0 again."
    return 0
}

# Write to a sysfs file. LGU2E_SYSWRITE only exists for the test suite.
sys_write() {
    if [ -n "$LGU2E_SYSWRITE" ]; then "$LGU2E_SYSWRITE" "$1" "$2"; else printf '%s' "$2" > "$1"; fi
}

# The running kernel's modules folder: /lib/modules, or /usr/lib/modules
# on webOS 26
mod_dir() {
    for _md in "${LGU2E_ROOT}/lib/modules/$(uname -r)" "${LGU2E_ROOT}/usr/lib/modules/$(uname -r)"; do
        [ -d "$_md" ] && { echo "$_md"; return 0; }
    done
    echo "${LGU2E_ROOT}/lib/modules/$(uname -r)"
}

# The kernel only loads modules LG signed (the 2026 models' webOS 26
# kernels), so no added driver can load, whoever built it
sig_enforced() { [ "$(sysval "$SYS_MODULES/module/parameters/sig_enforce")" = Y ]; }
# usbnet, the core most USB network drivers build on.  Some LG kernels (the
# LM21A family) leave it out, so drivers built for them come with their own
# usbnet.ko, pinned like any driver, and it's loaded first.
needs_usbnet() { [ ! -d "$SYS_MODULES/usbnet" ] && ! grep -q '/usbnet\.ko$' "$(mod_dir)/modules.builtin" 2>/dev/null; }
# uses_usbnet FILE: the driver is one of those built on usbnet (Realtek's and
# lan78xx aren't).  Modules for 4.x kernels have no name= line, so for those
# it's told by the usbnet function every such driver calls.
uses_usbnet() {
    _un=$(tr -c '[:alnum:]_=.-' '\n' < "$1" 2>/dev/null | sed -n 's/^name=//p' | head -n 1)
    case "$_un" in
        r8152|r8152_oot|lan78xx) return 1 ;;
        '') grep -q 'usbnet_probe' "$1" 2>/dev/null ;;
        *) return 0 ;;
    esac
}
# usbnet_row KERNEL: "url sha256" of the usbnet.ko built for KERNEL (and this
# TV's chip), from the tested or experimental tables.  A background job only
# has this part of the script, so run_detached hands it USBNET_ROW instead.
usbnet_row() {
    if [ -n "${LGU2E_TEST_USBNET:-}" ]; then echo "$LGU2E_TEST_USBNET"; return 0; fi
    if [ -n "${USBNET_ROW:-}" ]; then echo "$USBNET_ROW"; return 0; fi
    printf '%s\n%s\n' "$TESTED_DRIVERS" "$EXPERIMENTAL_DRIVERS" | while read -r _uk _uch _uf _us; do
        [ "$_uk" = "$1" ] && [ "$_uf" = usbnet.ko ] || continue
        _ufo=$1
        if [ "$_uch" != - ]; then
            [ "$(tv_soc)" = "$_uch" ] || continue
            _ufo=$1-$_uch
        fi
        echo "$EXPERIMENTAL_URL/$_ufo/usbnet.ko $_us"
        break
    done | grep .
}
# fetch_usbnet DIR: for a driver built on usbnet, on a kernel without it, put
# the pinned usbnet.ko in DIR (checked like the driver)
fetch_usbnet() {
    needs_usbnet || return 0
    _ur=$(usbnet_row "$(uname -r)") || return 0
    _uurl=${_ur% *} _usum=${_ur#* }
    _uf="$1/usbnet.ko"
    if [ -f "$_uf" ] && [ "$(sha256sum "$_uf" | awk '{print $1}')" = "$_usum" ]; then return 0; fi
    if fetch "$_uf.part" "$_uurl" && [ "$(sha256sum "$_uf.part" | awk '{print $1}')" = "$_usum" ]; then
        mv -f "$_uf.part" "$_uf" && return 0
    fi
    rm -f "$_uf.part"
    return 1
}
# load_usbnet DIR: load DIR/usbnet.ko first when one is pinned for this
# kernel (it leaves usbnet out) and it isn't loaded yet.  Prints why not, and
# fails, if it can't.
load_usbnet() {
    needs_usbnet || return 0
    # Only kernels known to leave usbnet out have one pinned; others have it
    # built in, even when /sys/module doesn't show it
    _ur=$(usbnet_row "$(uname -r)") || return 0
    _uf="$1/usbnet.ko"
    [ -r "$_uf" ] || { echo "$_uf is missing"; return 1; }
    [ "$(sha256sum "$_uf" | awk '{print $1}')" = "${_ur#* }" ] || { echo "$_uf isn't the usbnet.ko pinned for this kernel"; return 1; }
    module_fits "$_uf" || { echo "$_uf is built for another kernel"; return 1; }
    insmod "$_uf" 2>&1 || return 1
    echo "loaded usbnet first: this kernel leaves it out"
}

SIG_MSG="This kernel only loads drivers signed by LG (the 2026 models' webOS 26 kernels enforce it), so no added driver can load here.  Only the TV's built-in drivers work."

# The kernel a .ko file was built for (its vermagic), read without modinfo
# The kernel a driver module was built for, from its vermagic.  strings is
# about 40 times faster on a 2.6 MB module (0.03 s against 1.2 s on a C2),
# and status checks the loaded module several times, so it's used when the TV
# has it.  tr is the fallback for TVs without it.
module_kernel() {
    _mkv=""
    if command -v strings >/dev/null 2>&1; then
        _mkv=$(strings "$1" 2>/dev/null | sed -n 's/^vermagic=\([^ ]*\).*/\1/p' | head -n 1)
    fi
    [ -n "$_mkv" ] || _mkv=$(tr -c '[:alnum:]_=.+ -' '\n' < "$1" 2>/dev/null | sed -n 's/^vermagic=\([^ ]*\).*/\1/p' | head -n 1)
    [ -z "$_mkv" ] || echo "$_mkv"
}

# Better driver modules known to work on one exact kernel, as
# "url sha256 file author-page". They're built and published by their
# authors. get-driver checks the SHA-256 before keeping a download.
# known_driver KERNEL: "url sha256 file page ids mirror" for a driver module
# known to work on exactly that kernel.  Each one is pinned to a fixed commit
# and kept only if its SHA-256 matches.  ids are the USB adapters the module
# supports (from its own aliases): it's only offered when one is plugged in.
# mirror is a byte-for-byte copy in ohmybahgosh/lg-webos-usb-drivers, also at
# a fixed commit, tried only if the author's download fails.
known_driver() {
    _kdo=$(known_exact "$1"; known_by_soc "$1"; tested_driver "$1"; [ -n "${LGU2E_TEST_DRIVER:-}" ] && echo "$LGU2E_TEST_DRIVER")
    [ -n "$_kdo" ] || return 1
    echo "$_kdo"
}

known_exact() {
    case "$1" in
        5.4.268-329.ptl4tv.5)
            # DonZoomik's build of Realtek's v2.22.1 driver (2022 C2, 2024 C4 on webOS 25)
            echo "https://raw.githubusercontent.com/DonZoomik/webos-r8152/1ea8e98a24ef7443c590024d48947fee22d29cf1/r8152_oot.ko fe1691622747c106af44f7834675ec75ca3327a797c6bbec394e2998db66e8cb r8152_oot.ko https://github.com/DonZoomik/webos-r8152 045e:07ab,045e:07c6,045e:0927,045e:0c5e,04e8:a101,0955:09ff,0b05:1976,0b05:1d91,0bda:8050,0bda:8053,0bda:8152,0bda:8153,0bda:8155,0bda:8156,0bda:8157,0bda:815a,13b1:0041,17ef:304f,17ef:3052,17ef:3054,17ef:3057,17ef:3062,17ef:3069,17ef:3082,17ef:3098,17ef:7205,17ef:720a,17ef:720b,17ef:720c,17ef:7214,17ef:721e,17ef:8153,17ef:a359,17ef:a387,2357:0601,2baf:0012 https://raw.githubusercontent.com/ohmybahgosh/lg-webos-usb-drivers/b8970e766062d0086520aecb96a6c8343cea1f72/drivers/5.4.268-329.ptl4tv.5/r8152_oot.ko" ;;
        5.4.268-294.17.paparoa.pine.2)
            # mbenitez343's build of the kernel's own r8152 v1.10.11, for 2024
            # QNED and OLED (K25lp / Paparoa) on webOS 25, where LG removed
            # it.  Gigabit RTL8152/RTL8153 adapters only, not 2.5G ones.
            echo "https://raw.githubusercontent.com/mbenitez343/lg-webos-2024-ethernet-fix/05ad4588bbdf91825567726713650c4f4bf13fdc/r8152.ko 7c7c32586fabf4a65899362594a130923d01cb90309c209e04c45d91840273ba r8152.ko https://github.com/mbenitez343/lg-webos-2024-ethernet-fix 045e:07ab,045e:07c6,045e:0927,04e8:a101,0955:09ff,0bda:8050,0bda:8152,0bda:8153,13b1:0041,17ef:304f,17ef:3054,17ef:3062,17ef:3069,17ef:7205,17ef:720c,17ef:7214,17ef:721e,17ef:a387,2357:0601 https://raw.githubusercontent.com/ohmybahgosh/lg-webos-usb-drivers/b8970e766062d0086520aecb96a6c8343cea1f72/drivers/5.4.268-294.17.paparoa.pine.2/r8152.ko" ;;
        4.4.84-612.jcl4tv.40)
            # OCT0PUSCRIME's build of ASIX's own AX88179/178A driver (v1.19.0),
            # for webOS 5 (2020 UN7300), whose kernel has no ASIX driver
            echo "https://raw.githubusercontent.com/OCT0PUSCRIME/lg-webos-ax88179-driver/734b54c9489034886382a23625b753aab9e661de/ax88179_178a.ko c9aefe84ee61d7021d739af37d70214a4b82f4b449a5eaf3501cec1f21af1831 ax88179_178a.ko https://github.com/OCT0PUSCRIME/lg-webos-ax88179-driver 04e8:a100,0711:0179,0930:0a13,0b95:178a,0b95:1790,0df6:0072,17ef:304b,2001:4a00 https://raw.githubusercontent.com/ohmybahgosh/lg-webos-usb-drivers/b8970e766062d0086520aecb96a6c8343cea1f72/drivers/4.4.84-612.jcl4tv.40/ax88179_178a.ko" ;;
        5.4.268-294.24.papikonda.2)
            # dd3git's build of the ASIX driver from LG's kernel source, for
            # the K24 chip (tested on a 2025 B5).  Its vermagic says only
            # 5.4.268, so module_fits accepts it by its SHA-256.
            echo "https://raw.githubusercontent.com/dd3git/lg-webos-ax88179-driver/3a871c9ef7b21bdbc6d93dd2ca2bd07d94c08d37/ax88179_178a.ko f75802cfeca28381c9cf990e589f34bc21129d643408c40ca56b11b9ff1c1987 ax88179_178a.ko https://github.com/dd3git/lg-webos-ax88179-driver 04b4:3610,04e8:a100,050d:0128,0b95:178a,0b95:1790,0df6:0072,17ef:304b,2001:4a00 https://raw.githubusercontent.com/ohmybahgosh/lg-webos-usb-drivers/b8970e766062d0086520aecb96a6c8343cea1f72/drivers/5.4.268-294.24.papikonda.2/ax88179_178a.ko" ;;
    esac
    return 0
}

# Drivers built per chip (SoC) rather than per exact kernel.  Their vermagic
# carries only the base version (like 4.4.84), so the chip is checked too.
known_by_soc() {
    case "$(tv_soc)" in
        k5lp)
            case "$1" in
                4.4.84|4.4.84-*)
                    # throwaway96's builds of the kernel's own drivers for K5Lp
                    echo "https://raw.githubusercontent.com/throwaway96/webos-kernel-drivers/67cb647be62a0d516fc1e5ead24ce2f967a44bbd/armv7l-4.4.84-k5lp/drivers/net/usb/r8152.ko 4735b94db05247a1b3f2d40a25179abfc4b06c60692e4a8edacc888df16ad9c4 r8152.ko https://github.com/throwaway96/webos-kernel-drivers 04e8:a101,0955:09ff,0bda:8152,0bda:8153,17ef:304f,17ef:7205 https://raw.githubusercontent.com/ohmybahgosh/lg-webos-usb-drivers/b8970e766062d0086520aecb96a6c8343cea1f72/drivers/k5lp-4.4.84/r8152.ko"
                    echo "https://raw.githubusercontent.com/throwaway96/webos-kernel-drivers/67cb647be62a0d516fc1e5ead24ce2f967a44bbd/armv7l-4.4.84-k5lp/drivers/net/usb/ax88179_178a.ko dabd33606f30197d1eb58e7c8b02549ebcca3a8015504da6b0d6c2fb97c711fd ax88179_178a.ko https://github.com/throwaway96/webos-kernel-drivers 04e8:a100,0b95:178a,0b95:1790,0df6:0072,17ef:304b,2001:4a00 https://raw.githubusercontent.com/ohmybahgosh/lg-webos-usb-drivers/b8970e766062d0086520aecb96a6c8343cea1f72/drivers/k5lp-4.4.84/ax88179_178a.ko" ;;
            esac ;;
    esac
    return 0
}

# The TV's chip (SoC), lowercase, like k5lp or o22
tv_soc() {
    _ts=""
    if command -v nyx-cmd >/dev/null 2>&1; then
        _ts=$({ if command -v timeout >/dev/null 2>&1; then timeout 5 nyx-cmd DeviceInfo query device_name; else nyx-cmd DeviceInfo query device_name; fi; } 2>/dev/null | head -n 1 | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9_')
    fi
    # Some TVs answer nothing there when the app runs the script (a 2020
    # UN7300 on webOS 5 did, though it answers over SSH).  The
    # firmware is built per chip and names it as the machine name too.
    if [ -z "$_ts" ] && [ -r "${LGU2E_ROOT}/etc/prefs/properties/machineName" ]; then
        _ts=$(head -n 1 "${LGU2E_ROOT}/etc/prefs/properties/machineName" 2>/dev/null | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9_')
    fi
    # Or the board type the app passes on, like K6LP_ATSC_US
    if [ -z "$_ts" ] && [ -n "${LGU2E_APP_BOARD:-}" ]; then
        case "$LGU2E_APP_BOARD" in *[!A-Za-z0-9_.-]*) ;; *) _ts=$(echo "${LGU2E_APP_BOARD%%_*}" | tr 'A-Z' 'a-z' | tr -cd 'a-z0-9') ;; esac
    fi
    [ -z "$_ts" ] || echo "$_ts"
}

# module_fits FILE: FILE is built for the kernel running now.  Its vermagic
# names this kernel, or it's a known driver for this kernel by SHA-256 (some
# builds carry only the base version, like 5.4.268, and the TV loads them).
module_fits() {
    _mfk=$(module_kernel "$1")
    if [ -z "$_mfk" ] || [ "$_mfk" = "$(uname -r)" ]; then return 0; fi
    command -v sha256sum >/dev/null 2>&1 || return 1
    _mfs=$(sha256sum "$1" | awk '{print $1}')
    known_driver "$(uname -r)" | awk -v s="$_mfs" '$2 == s {f = 1} END {exit !f}'
}

# Load the --module driver, but only if it's the exact file that was
# installed and it was built for the kernel running now. A firmware update
# can change the kernel while root survives; loading a module built for
# another kernel can crash the TV, so it's skipped instead.
load_module() {
    [ -n "$MODULE" ] || return 0
    _m=${DRIVER:-${MODULE##*/}}
    _m=${_m%.ko}
    _mk=""
    [ -r "$MODULE" ] && _mk=$(module_kernel "$MODULE")
    if [ -d "$SYS_MODULES/$_m" ]; then
        echo "Module $_m already loaded."
    elif sig_enforced; then
        echo "Not loading $MODULE: $SIG_MSG"
    elif [ ! -r "$MODULE" ]; then
        echo "Module file $MODULE is missing. Skipping it."
    elif ! module_fits "$MODULE"; then
        echo "Not loading $MODULE: it's built for kernel $_mk, but the TV now runs $(uname -r) (a firmware update?). The adapter stays on its current driver."
    elif [ -n "$MODULE_SHA" ] && command -v sha256sum >/dev/null 2>&1 && \
         [ "$(sha256sum "$MODULE" | awk '{print $1}')" != "$MODULE_SHA" ]; then
        echo "Not loading $MODULE: the file changed since it was installed. Run install again if that was you."
    elif uses_usbnet "$MODULE" && ! _lu=$(load_usbnet "$(dirname "$MODULE")"); then
        echo "Not loading $MODULE: $_lu."
    elif insmod "$MODULE"; then
        echo "Loaded module $MODULE."
    else
        echo "insmod $MODULE failed (built for another kernel?). See dmesg. Carrying on without it."
    fi
}

# True when any interface of USB device $1 is bound to $DRIVER
on_driver() {
    for _i in "$USB_DEVS/$1"/*:*; do
        [ "$(nic_driver_path "$_i")" = "${2:-$DRIVER}" ] && return 0
    done
    return 1
}
nic_driver_path() { _l=$(readlink "$1/driver" 2>/dev/null) && echo "${_l##*/}"; }

# Turn off scatter-gather on adapters run by $DRIVER. On LG's xHCI it makes
# the TV's USB controller hang after a while (found by DonZoomik).
disable_sg() {
    for _p in "$NET"/*; do
        _f="$_p/rtl_adv/sg_en"
        [ -w "$_f" ] || continue
        [ "$(nic_driver "${_p##*/}")" = "$DRIVER" ] || continue
        [ "$(sysval "$_f")" = disable ] || sys_write "$_f" disable 2>/dev/null
    done
    return 0
}

# Driver takeover. The kernel gives many Realtek adapters to a generic
# driver (cdc_ncm, or cdc_ether when the kernel has no Realtek driver at all),
# even when a better driver module is loaded. Move each one over to $DRIVER.
# If that doesn't take within a few seconds, give it back. Each device gets
# one try per boot, so a driver that doesn't support it can't cause repeated
# drops.
#
# Only devices the module says it supports (its USB IDs) are moved, so a phone
# tethered over cdc_ether is never touched.  A module that lists no IDs is
# trusted with cdc_ncm only, as before.
TAKEOVER_STATE=${RUN_DIR:-/tmp}/lg-usb-2-eth0.takeover
GENERIC_DRIVERS="cdc_ncm cdc_ether"

# module_ids FILE: the vid:pid pairs a .ko declares, lowercase, space-separated
module_ids() {
    tr -c '[:alnum:]_=:*' '\n' < "$1" 2>/dev/null | sed -n 's/^alias=usb:v\([0-9A-Fa-f]\{4\}\)p\([0-9A-Fa-f]\{4\}\).*/\1:\2/p' \
        | tr 'A-F' 'a-f' | sort -u | tr '\n' ' '
}

# Read once and kept: the module file can't change under us (its checksum
# was checked before it was loaded)
TAKEOVER_IDS=""
TAKEOVER_IDS_READ=0
takeover_ids() {
    [ "$TAKEOVER_IDS_READ" = 1 ] && return 0
    TAKEOVER_IDS_READ=1
    [ -n "$MODULE" ] && [ -r "$MODULE" ] && TAKEOVER_IDS=$(module_ids "$MODULE")
    return 0
}

# takeover_fits NAME: NAME is on a generic driver and $DRIVER should get it.
# Sets _gd to the generic driver and _tok to the device's one-try token.
takeover_fits() {
    _gd=$(nic_driver "$1")
    case " $GENERIC_DRIVERS " in
        *" $_gd "*) ;;
        # The kernel's own r8152, which Realtek mode may have moved it to:
        # only for another driver whose module lists the adapter (below)
        *) [ "$_gd" = r8152 ] && [ -n "$DRIVER" ] && [ "$DRIVER" != r8152 ] || return 1 ;;
    esac
    _ifc=$(readlink -f "$NET/$1/device") || return 1
    _in=${_ifc##*/}
    _dev=${_in%%:*}
    _vid=$(sysval "$USB_DEVS/$_dev/idVendor"); _pid=$(sysval "$USB_DEVS/$_dev/idProduct")
    _tok="$(sysval "$USB_DEVS/$_dev/busnum"):$(sysval "$USB_DEVS/$_dev/devnum"):$_vid:$_pid"
    takeover_ids
    if [ -n "$TAKEOVER_IDS" ]; then
        case " $TAKEOVER_IDS " in *" $_vid:$_pid "*) return 0 ;; *) return 1 ;; esac
    fi
    [ "$_gd" = cdc_ncm ]
}

# Realtek mode.  Many Realtek adapters have a Realtek-only USB configuration
# (the first) and a standard NCM or ECM one.  Kernels before 5.11 pick the
# standard one, so cdc_ncm or cdc_ether takes the adapter even when r8152 is
# built in (like on a 2019 C9, kernel 4.4), and r8152 can't claim it in that
# mode.  Newer kernels switch it back on their own; this does the same.  One
# try per plug-in, and if r8152 doesn't take it within 5 s, the adapter goes
# back to the configuration it was in, and status suggests a driver from
# get-driver or test-driver instead.  Only with REALTEK_MODE=1 and no driver
# module of our own (take_over handles those).
realtek_mode() {
    [ "$REALTEK_MODE" = 1 ] || return 0
    [ -z "$DRIVER" ] || return 0
    [ -d "$USB_DRIVERS/r8152" ] || return 0
    for _p in "$NET"/*; do
        _n=${_p##*/}
        is_usb_nic "$_n" || continue
        _gd=$(nic_driver "$_n")
        case " $GENERIC_DRIVERS " in *" $_gd "*) ;; *) continue ;; esac
        _ifc=$(readlink -f "$NET/$_n/device") || continue
        _in=${_ifc##*/}
        _dev=${_in%%:*}
        _vid=$(sysval "$USB_DEVS/$_dev/idVendor"); _pid=$(sysval "$USB_DEVS/$_dev/idProduct")
        case "$_vid:$_pid" in 0bda:8152|0bda:8153) ;; *) continue ;; esac
        _cfg=$(sysval "$USB_DEVS/$_dev/bConfigurationValue")
        [ -n "$_cfg" ] && [ "$_cfg" != 1 ] || continue
        _ncf=$(sysval "$USB_DEVS/$_dev/bNumConfigurations")
        case "$_ncf" in ''|*[!0-9]*) continue ;; esac
        [ "$_ncf" -ge 2 ] || continue
        _tok="cfg:$(sysval "$USB_DEVS/$_dev/busnum"):$(sysval "$USB_DEVS/$_dev/devnum"):$_vid:$_pid"
        grep -qx "$_tok" "$TAKEOVER_STATE" 2>/dev/null && continue
        echo "$_tok" >> "$TAKEOVER_STATE"
        echo "USB $_n ($_dev, $_vid:$_pid): $_gd -> r8152, switching it from USB configuration $_cfg to its Realtek mode (1)"
        if ! sys_write "$USB_DEVS/$_dev/bConfigurationValue" 1 2>/dev/null; then
            echo "Could not switch it. Leaving it as it is."
            continue
        fi
        _t=0
        while [ "$_t" -lt 5 ] && ! on_driver "$_dev" r8152; do sleep 1; _t=$((_t + 1)); done
        if on_driver "$_dev" r8152; then
            echo "Now on r8152."
            echo "ok $_vid:$_pid" > "$REALTEK_STATE"
            continue
        fi
        echo "r8152 did not take it. Putting it back in USB configuration $_cfg."
        echo "failed $_vid:$_pid" > "$REALTEK_STATE"
        sys_write "$USB_DEVS/$_dev/bConfigurationValue" "$_cfg" 2>/dev/null
    done
    return 0
}

# ASIX mode.  The newer AX88179B (0b95:1790, later chip revisions) exposes
# several USB configurations and defaults to the CDC-NCM one, not its vendor
# one.  On a kernel with cdc_ncm that still binds (slower); on a kernel
# without it, like webOS 26 qilian.6, nothing binds at all, so ax88179_178a
# (which needs the vendor-specific interface in configuration 1) never sees
# the adapter.  When our ax88179_178a is loaded, switch such an adapter to
# configuration 1 so its vendor interface appears and ax88179_178a claims it,
# the same move realtek_mode makes for Realtek.  One try per plug-in; revert
# if it does not take within 5 s (#90).
asix_mode() {
    [ "$DRIVER" = ax88179_178a ] || return 0
    [ -d "$USB_DRIVERS/ax88179_178a" ] || return 0
    for _p in "$USB_DEVS"/*; do
        [ -f "$_p/idVendor" ] || continue
        _dev=${_p##*/}
        _vid=$(sysval "$_p/idVendor"); _pid=$(sysval "$_p/idProduct")
        case "$_vid:$_pid" in 0b95:1790|0b95:178a) ;; *) continue ;; esac
        on_driver "$_dev" ax88179_178a && continue
        _cfg=$(sysval "$_p/bConfigurationValue")
        [ -n "$_cfg" ] && [ "$_cfg" != 1 ] || continue
        _ncf=$(sysval "$_p/bNumConfigurations")
        case "$_ncf" in ''|*[!0-9]*) continue ;; esac
        [ "$_ncf" -ge 2 ] || continue
        _tok="cfg:$(sysval "$_p/busnum"):$(sysval "$_p/devnum"):$_vid:$_pid"
        grep -qx "$_tok" "$TAKEOVER_STATE" 2>/dev/null && continue
        echo "$_tok" >> "$TAKEOVER_STATE"
        echo "USB ($_dev, $_vid:$_pid): switching it from USB configuration $_cfg to configuration 1 so ax88179_178a can claim it"
        if ! sys_write "$_p/bConfigurationValue" 1 2>/dev/null; then
            echo "Could not switch it. Leaving it as it is."
            continue
        fi
        _t=0
        while [ "$_t" -lt 5 ] && ! on_driver "$_dev" ax88179_178a; do sleep 1; _t=$((_t + 1)); done
        if on_driver "$_dev" ax88179_178a; then
            echo "Now on ax88179_178a."
            continue
        fi
        echo "ax88179_178a did not take it. Putting it back in USB configuration $_cfg."
        sys_write "$_p/bConfigurationValue" "$_cfg" 2>/dev/null
    done
    return 0
}

# compact_mem: ask the kernel to gather free memory into bigger pieces.  The
# faster Realtek driver needs ten 64 KB pieces for an RTL8156 when its link
# goes up.  A C2 woken from standby didn't have them, so the link couldn't
# come up ("RTNETLINK answers: Cannot allocate memory") and the adapter went
# back to the generic driver, which needs only 16 KB pieces.
compact_mem() {
    [ -e "${LGU2E_ROOT}/proc/sys/vm/compact_memory" ] || return 0
    sys_write "${LGU2E_ROOT}/proc/sys/vm/compact_memory" 1 2>/dev/null
    return 0
}

# link_up IF: bring IF up.  Out of memory (see compact_mem): gather free
# memory and try again, then drop the file cache too and try once more.
link_up() {
    _lue=$(ip link set dev "$1" up 2>&1) && return 0
    case "$_lue" in
        *"allocate memory"*) ;;
        *) [ -n "$_lue" ] && echo "$_lue"; return 1 ;;
    esac
    echo "Not enough free memory in one piece for $1's driver.  Freeing some and trying again."
    compact_mem
    sleep 1
    ip link set dev "$1" up 2>/dev/null && { echo "$1 is up."; return 0; }
    [ -e "${LGU2E_ROOT}/proc/sys/vm/drop_caches" ] && sys_write "${LGU2E_ROOT}/proc/sys/vm/drop_caches" 1 2>/dev/null
    compact_mem
    sleep 1
    _lue=$(ip link set dev "$1" up 2>&1) && { echo "$1 is up."; return 0; }
    echo "$_lue"
    return 1
}

take_over() {
    realtek_mode
    asix_mode
    [ -n "$DRIVER" ] || return 0
    if [ ! -d "$USB_DRIVERS/$DRIVER" ]; then
        echo "Driver $DRIVER is not loaded, so the adapter stays on its current driver."
        return 0
    fi
    for _p in "$NET"/*; do
        _n=${_p##*/}
        is_usb_nic "$_n" || continue
        takeover_fits "$_n" || continue
        grep -qx "$_tok" "$TAKEOVER_STATE" 2>/dev/null && continue
        echo "$_tok" >> "$TAKEOVER_STATE"
        echo "USB $_n ($_dev, $_vid:$_pid): $_gd -> $DRIVER"
        compact_mem
        if ! sys_write "$USB_DRIVERS/$_gd/unbind" "$_in" 2>/dev/null; then
            echo "Could not release it from $_gd. Leaving it as it is."
            continue
        fi
        # The driver may switch the adapter's USB configuration, which makes
        # the bind look like it failed even when it worked, so check after.
        sys_write "$USB_DRIVERS/$DRIVER/bind" "$_in" 2>/dev/null
        _t=0
        while [ "$_t" -lt 5 ] && ! on_driver "$_dev"; do sleep 1; _t=$((_t + 1)); done
        if on_driver "$_dev"; then
            echo "Now on $DRIVER."
            continue
        fi
        echo "$DRIVER did not take it. Giving it back to $_gd."
        [ -d "$_ifc" ] && sys_write "$USB_DRIVERS/$_gd/bind" "$_in" 2>/dev/null
    done
    disable_sg
    return 0
}

# quick_back: eth0 lost its link with the TV on.  Pulling a USB drive from a
# C2 made the adapter drop off USB for a moment too (power on the ports
# dipped), and it came back on the generic driver.  Moving it only after
# webOS had connected it there cost about 20 seconds offline.  So check
# every second, for up to QUICK_SECS, and if it's back before its link is up
# (webOS hasn't started on it), move it now.  False when eth0 is still on
# the faster driver (only the cable link dropped), when it isn't back in
# time, or when its link is already up: then the usual check handles it.
quick_back() {
    _qs=0
    while [ "$_qs" -lt "$QUICK_SECS" ]; do
        _qd=$(readlink "$NET/eth0/device/driver" 2>/dev/null)
        [ "${_qd##*/}" = "$DRIVER" ] && return 1
        # The built-in port is eth0 (no adapter): nothing to catch
        [ -e "$NET/eth0" ] && ! is_usb_nic eth0 && return 1
        if takeover_pending; then
            _qc=""
            { read -r _qc < "$NET/$_n/carrier"; } 2>/dev/null
            [ "$_qc" = 1 ] && return 1
            [ -n "$(iface_ipv4 "$_n")" ] && return 1
            # eth0 was gone, so the drop isn't in the connection history yet
            if [ -z "$LINK_LOST" ]; then
                _ut=""
                { read -r _ut _ < "${LGU2E_ROOT}/proc/uptime"; } 2>/dev/null
                link_seen 0 "${_ut%%.*}"
            fi
            echo "=== $(date) adapter is back on a generic driver after ${_qs}s: moving it to $DRIVER now, before webOS connects it ==="
            link_event generic
            takeover_after_standby now
            return 0
        fi
        sleep 1
        _qs=$((_qs + 1))
    done
    return 1
}

# Wait up to 10 s for a USB network device to come back after a takeover
wait_for_nic() {
    _t=0
    while [ "$_t" -lt 10 ] && [ -z "$(find_usb_nic)" ]; do sleep 1; _t=$((_t + 1)); done
}

# --watch: keep following the adapter after boot. Plugged in: swap it in.
# Unplugged: give eth0 back to the built-in port, so the TV is never left
# without an eth0. Logs only when something happens.
# True when an adapter is on cdc_ncm and hasn't had its one try yet. A new
# USB enumeration (after standby, a USB reset or a replug) counts as new.
takeover_pending() {
    for _p in "$NET"/*; do
        _n=${_p##*/}
        is_usb_nic "$_n" || continue
        takeover_fits "$_n" || continue
        grep -qx "$_tok" "$TAKEOVER_STATE" 2>/dev/null || return 0
    done
    return 1
}

iface_ipv4() { ip -o -4 addr show dev "$1" 2>/dev/null | awk '{print $4; exit}'; }
# drv_gateway IF: the router webOS's connection manager got IF's address from
drv_gateway() {
    _gs=$(cm_service ethernet "$(sysval "$NET/$1/address")") || return 0
    connmanctl services "$_gs" 2>/dev/null | sed -n 's/^ *IPv4 = \[.*Gateway=\([0-9.]*\).*/\1/p' | head -n 1
}
# drv_counters IF: the adapter's packet counts and the TV's own IP and ICMP
# counts, to see, when nothing gets through, where packets go: never
# arriving (rx doesn't grow), arriving but with no handler for their type
# (nohandler), thrown away by IP (hdrerr, addrerr, discard) or for a bad
# checksum (csum), or delivered (icmp echoreps grows)
drv_counters() {
    _cs="$NET/$1/statistics"
    printf 'rx %s/err %s/drop %s/nohandler %s, tx %s/err %s, %s' \
        "$(sysval "$_cs/rx_packets")" "$(sysval "$_cs/rx_errors")" "$(sysval "$_cs/rx_dropped")" "$(sysval "$_cs/rx_nohandler")" \
        "$(sysval "$_cs/tx_packets")" "$(sysval "$_cs/tx_errors")" \
        "$(awk 'function g(k, f) { return (k SUBSEP f) in c ? v[k, c[k, f]] : "?" }
            $1 ~ /^(Ip|Icmp|Tcp|Udp):$/ { k = $1; if (!h[k]) { for (i = 2; i <= NF; i++) c[k, $i] = i; h[k] = 1; next } for (i = 2; i <= NF; i++) v[k, i] = $i }
            END { printf "ip in %s hdrerr %s addrerr %s discard %s, icmp in %s echoreps %s, csum errors Icmp=%s Tcp=%s Udp=%s",
                g("Ip:", "InReceives"), g("Ip:", "InHdrErrors"), g("Ip:", "InAddrErrors"), g("Ip:", "InDiscards"),
                g("Icmp:", "InMsgs"), g("Icmp:", "InEchoReps"),
                g("Icmp:", "InCsumErrors"), g("Tcp:", "InCsumErrors"), g("Udp:", "InCsumErrors") }' /proc/net/snmp 2>/dev/null)"
}
# drv_neigh_ok IF ADDR: ADDR answered IF's ARP (its MAC is known on IF)
drv_neigh_ok() {
    ip neigh show dev "$1" 2>/dev/null | awk -v a="$2" '$1 == a && /lladdr/ && !/FAILED|INCOMPLETE/ { f = 1 } END { exit !f }'
}
# real_ipv4 IF: an address from the network, not a 169.254 one the TV gives
# itself when DHCP doesn't answer (a C2's adapter did after a restart), which
# goes nowhere
real_ipv4() { _ri=$(iface_ipv4 "$1"); case "$_ri" in ''|169.254.*) return 1 ;; esac; echo "$_ri"; }
# The interface the default route goes out.  Not always field 5: with only a
# 169.254 address, the route is "default dev eth0 scope link"
def_iface() { ip route 2>/dev/null | awk '/^default/ { for (i = 2; i < NF; i++) if ($i == "dev") { print $(i + 1); exit } }'; }

# nic_usb_id IFACE: the interface's name and the USB device it sits on (its
# bus and device number), which change when the adapter disconnects and
# comes back as a new USB device
nic_usb_id() {
    _ul=$(readlink -f "$NET/$1/device" 2>/dev/null) || return 0
    echo "$1 $(cat "${_ul%/*}/busnum" 2>/dev/null)-$(cat "${_ul%/*}/devnum" 2>/dev/null)"
}

# drv_wait_addr: wait up to NET_CHECK seconds for the adapter to get an address
drv_wait_addr() {
    _dtt=0
    while [ "$_dtt" -lt "$NET_CHECK" ]; do
        _dtn=$(find_usb_nic)
        [ -n "$_dtn" ] && [ -n "$(iface_ipv4 "$_dtn")" ] && return 0
        sleep 2
        _dtt=$((_dtt + 2))
    done
    return 1
}

# test-driver's detached part: load $MODULE, move the adapter to $DRIVER,
# and write how it went to $DRVTEST_FILE (key=value lines).  It runs
# detached because moving the adapter can drop the session that started it.
drv_try() {
    _dtl=$(dmesg 2>/dev/null | wc -l)
    _dtb=""
    _dtn=$(find_usb_nic)
    [ -n "$_dtn" ] && _dtb=$(nic_driver "$_dtn")
    _dte="" _dtu="" _dtr2=""
    if [ -d "$SYS_MODULES/$DRIVER" ]; then
        _dtd=already
    else
        _dtd=""
        # A driver built on usbnet: load the pinned usbnet.ko first, and say
        # what happened to it in the report
        if uses_usbnet "$MODULE"; then
            if ! needs_usbnet; then _dtu="already in the kernel"
            elif ! usbnet_row "$(uname -r)" > /dev/null; then _dtu="none pinned for this kernel"
            elif _dtu=$(load_usbnet "$(dirname "$MODULE")"); then _dtu=$(echo "$_dtu" | tail -n 1)
            else _dtd=no; _dte=$_dtu; _dtu="failed to load"
            fi
        fi
        if [ -z "$_dtd" ]; then
            if _dte=$(insmod "$MODULE" 2>&1); then _dtd=yes; else _dtd=no; fi
        fi
    fi
    echo "Loading $DRIVER: $_dtd${_dte:+ ($_dte)}"
    if [ "$_dtd" != no ]; then
        rm -f "$TAKEOVER_STATE"
        take_over
        wait_for_nic
        [ "${DRVTEST_SWAP:-0}" = 1 ] && swap_in
        # Which USB device the adapter is on now, to notice if it reconnects
        _dtid=$(nic_usb_id "$(find_usb_nic)")
        # Give webOS time to bring the network up on it
        drv_wait_addr
        # Still no address: take the link down and up so webOS sees it, as
        # after standby, and wait again.  An older webOS can be slow to
        # notice the new eth0 (issue #17: it came up and worked a bit later).
        _dtn=$(find_usb_nic)
        if [ -n "$_dtn" ] && [ -z "$(iface_ipv4 "$_dtn")" ]; then
            echo "No address yet on $_dtn.  Taking the link down and up so webOS sees it."
            ip link set dev "$_dtn" down
            sleep 2
            link_up "$_dtn"
            drv_wait_addr
        fi
        # Still nothing, and the adapter came back as a new USB device while
        # its driver took it (an AX88179A does, issue #20): nothing has set
        # up the new interface yet, so do that once more and wait again
        wait_for_nic
        _dtn=$(find_usb_nic)
        if [ -n "$_dtn" ] && [ -z "$(iface_ipv4 "$_dtn")" ] && [ -n "$_dtid" ] && [ "$(nic_usb_id "$_dtn")" != "$_dtid" ]; then
            _dtr2=yes
            echo "The adapter reconnected as a new USB device ($_dtn).  Setting it up again."
            [ "${DRVTEST_SWAP:-0}" = 1 ] && swap_in
            _dtn=$(find_usb_nic)
            [ -n "$_dtn" ] && ip link set dev "$_dtn" up
            drv_wait_addr
        fi
    fi
    _dtn=$(find_usb_nic)
    _dtv="" _dtc="" _dts="" _dta=no _dtp="" _dtg="" _dtrp="" _dtx0="" _dtx1="" _dtpm=""
    if [ -n "$_dtn" ]; then
        _dtv=$(nic_driver "$_dtn")
        _dtc=$(sysval "$NET/$_dtn/carrier" 2>/dev/null)
        _dts=$(sysval "$NET/$_dtn/speed" 2>/dev/null)
        case "$(iface_ipv4 "$_dtn")" in
            '') ;;
            # One the TV gave itself: the router didn't answer, so the adapter
            # isn't getting anything through
            169.254.*) _dta=169.254-only ;;
            *)
                _dta=yes
                _dtx0=$(drv_counters "$_dtn")
                if ! command -v ping >/dev/null 2>&1; then _dtp=skipped
                elif ping -c 3 -W 3 -I "$_dtn" 1.1.1.1 > /dev/null 2>&1; then _dtp=ok
                else
                    # With the adapter still eth1 and Wi-Fi on, the TV's
                    # internet goes out Wi-Fi, and a ping out the adapter has
                    # no route to 1.1.1.1 (a 2022 UQ76, issue #25).  The router
                    # it got its address from answering shows it works.
                    _dgw=$(drv_gateway "$_dtn")
                    # No gateway from webOS for it: try the one the TV uses
                    [ -n "$_dgw" ] || _dgw=$(ip route 2>/dev/null | awk '/^default/ { for (i = 2; i < NF; i++) if ($i == "via") { print $(i + 1); exit } }')
                    if [ -n "$_dgw" ] && ping -c 3 -W 3 -I "$_dtn" "$_dgw" > /dev/null 2>&1; then _dtp=router
                    # The router answered the adapter's ARP but not its ping.
                    # That isn't enough: a 2022 UQ76's driver got an address
                    # and ARP answers, yet carried no internet traffic at all
                    # (issue #27), so it's reported, not counted as working
                    elif [ -n "$_dgw" ] && drv_neigh_ok "$_dtn" "$_dgw"; then _dtp=router-arp
                    else _dtp=failed
                    fi
                    _dtg=$_dgw
                    _dtx1=$(drv_counters "$_dtn")
                    # Still no answer: try once more with the adapter taking
                    # every packet (promiscuous), which shows whether it
                    # drops the ones addressed to it, while broadcasts like
                    # ARP and DHCP get through (issue #27)
                    if [ "$_dtp" != router ] && [ -n "$_dgw" ] && ip link set dev "$_dtn" promisc on 2>/dev/null; then
                        if ping -c 3 -W 3 -I "$_dtn" "$_dgw" > /dev/null 2>&1; then _dtpm=ok; else _dtpm=failed; fi
                        ip link set dev "$_dtn" promisc off 2>/dev/null
                    fi
                    _dtrp="$(cat /proc/sys/net/ipv4/conf/all/rp_filter 2>/dev/null)/$(cat "/proc/sys/net/ipv4/conf/$_dtn/rp_filter" 2>/dev/null)"
                fi ;;
        esac
    fi
    if [ "$_dtd" = no ]; then _dtr=no-load
    elif [ "$_dtv" != "$DRIVER" ]; then _dtr=not-used
    elif [ "$_dtp" = ok ] || [ "$_dtp" = skipped ] || [ "$_dtp" = router ]; then _dtr=works
    elif [ "$_dtc" = 1 ]; then _dtr=no-internet
    else _dtr=no-link
    fi
    {
        grep -E '^(kernel|chip|adapter|folder|file|sha|boot|started)=' "$DRVTEST_FILE" 2>/dev/null
        echo "state=done"
        echo "result=$_dtr"
        echo "before=$_dtb"
        echo "loaded=$_dtd"
        [ -n "$_dte" ] && echo "insmod=$(echo "$_dte" | head -n 1)"
        [ -n "$_dtu" ] && echo "usbnet=$_dtu"
        [ -n "$_dtr2" ] && echo "reconnected=yes"
        echo "iface=$_dtn"
        echo "driver=$_dtv"
        echo "carrier=$_dtc"
        echo "speed=$_dts"
        echo "address=$_dta"
        echo "ping=$_dtp"
        [ -n "$_dtg" ] && echo "gateway=$_dtg"
        [ -n "$_dtrp" ] && echo "rpfilter=$_dtrp"
        [ -n "$_dtx1" ] && echo "counters=$_dtx0 -> $_dtx1"
        [ -n "$_dtpm" ] && echo "promisc=$_dtpm"
        # What the kernel said about it, with MAC addresses hidden
        dmesg 2>/dev/null | tail -n +$((_dtl + 1)) | grep -iE 'r8152|usb|eth|cdc|ax88|asix|dm96|lan78|symbol|oops|bug|trace' | tail -n 20 \
            | sed 's/\(\([0-9a-fA-F]\{2\}:\)\{3\}\)\([0-9a-fA-F]\{2\}:\)\{2\}[0-9a-fA-F]\{2\}/\1xx:xx:xx/g; s/^/dmesg=/'
    } > "$DRVTEST_FILE.new"
    mv -f "$DRVTEST_FILE.new" "$DRVTEST_FILE"
    sync
    echo "Result: $_dtr"
}

# wait_ipv4 SECONDS: wait for eth0 to have an IPv4 address (webOS's DHCP)
wait_ipv4() {
    _w=0
    while [ "$_w" -lt "$1" ]; do
        [ -n "$(iface_ipv4 eth0)" ] && return 0
        sleep 2
        _w=$((_w + 2))
    done
    [ -n "$(iface_ipv4 eth0)" ]
}

# After standby the adapter comes back on the generic driver, and webOS
# connects it again.  Moving it to the faster driver while webOS is still
# doing that left a C2 showing "no connection" until a reboot.  So: let
# webOS finish first, move the adapter, then make sure webOS reconnected
# it.  If not, take the link down and up so webOS notices it, and if that
# doesn't help either, give the adapter back to the generic driver, which
# was working.  Only checked when eth0 had an address before the move.
# With "now" (quick_back: it's back before webOS started on it), move it
# straight away, and check after as when it had an address.
takeover_after_standby() {
    _hadip=""
    if [ "${1:-}" = now ]; then _hadip=1
    else wait_ipv4 "$NET_SETTLE" && _hadip=1
    fi
    take_over
    _sdev=$_dev _sgd=$_gd
    wait_for_nic
    _u=$(find_usb_nic)
    [ -n "$_u" ] && [ "$_u" != eth0 ] && swap_in
    [ -n "$_hadip" ] || return 0
    on_driver "$_sdev" || return 0
    wait_ipv4 "$NET_CHECK" && return 0
    echo "eth0 has no address ${NET_CHECK}s after the move.  Taking the link down and up so webOS sees it again."
    ip link set dev eth0 down
    sleep 2
    link_up eth0
    if wait_ipv4 "$NET_CHECK"; then echo "eth0 is connected again."; return 0; fi
    echo "Still no address.  Giving the adapter back to $_sgd, which was working, until the next boot."
    # Re-plugging it in software lets the kernel pick the generic driver,
    # as after standby.  It counts as tried, so it isn't moved again.
    sys_write "$USB_DEVS/$_sdev/authorized" 0
    sleep 2
    sys_write "$USB_DEVS/$_sdev/authorized" 1
    wait_for_nic
    _u=$(find_usb_nic)
    [ -n "$_u" ] && [ "$_u" != eth0 ] && swap_in
    if wait_ipv4 "$NET_CHECK"; then echo "eth0 is connected again, on $_sgd."; else echo "eth0 still has no address.  Rebooting the TV fixes it."; fi
    return 0
}

# Wi-Fi's switch in webOS, through its own connection manager: the same
# switch as in the TV's network settings.  Only --wifi-fallback uses these.
# wifi_status prints enabled, disabled, or nothing when it can't tell.
wifi_status() {
    _ws=$(luna-send -n 1 luna://com.webos.service.wifi/getstatus '{}' 2>/dev/null)
    case "$_ws" in
        *'"serviceDisabled"'*) echo disabled ;;
        *'"returnValue":true'*|*'"returnValue": true'*) echo enabled ;;
    esac
}
wifi_set() {
    case "$(luna-send -n 1 luna://com.webos.service.connectionmanager/setstate "{\"wifi\":\"$1\"}" 2>/dev/null)" in
        *'"returnValue":true'*|*'"returnValue": true'*) return 0 ;;
    esac
    return 1
}

# eth0 has had no cable link for a while: turn Wi-Fi on, but only if it's
# off (if it's on, webOS already uses it).  One try per outage.
wifi_fallback() {
    _wifi_tried=1
    [ "$(wifi_status)" = disabled ] || return 0
    echo "=== $(date) eth0 has had no cable link for ${_down}s: turning Wi-Fi on ==="
    if wifi_set enabled; then
        echo on > "$WIFI_MARK"
        _wifi_on=1
    else
        echo "Could not turn Wi-Fi on."
    fi
}

# The cable works again: turn off the Wi-Fi the fallback turned on.  While
# Wi-Fi is connected, webOS sends traffic over it instead of eth0.
wifi_back() {
    echo "=== $(date) eth0 has its cable link back: turning Wi-Fi off again ==="
    wifi_set disabled || echo "Could not turn Wi-Fi off.  Turn it off in the TV's network settings."
    rm -f "$WIFI_MARK"
    _wifi_on=""
}

# --wifi-wake.  On some TVs (an LG G6 on webOS 26, discussion #19), Wake on
# LAN over Wi-Fi stops working in standby while the USB adapter is the main
# connection: the TV drops off the Wi-Fi network.  Disconnecting only the
# adapter's network session just before standby keeps Wi-Fi ready for wake.
# The adapter stays plugged in and stays eth0, and on wake it's connected
# again and put back ahead of Wi-Fi.  ConnMan is webOS's connection manager.

# cm_service KIND MAC [active]: ConnMan's service for the interface with that
# MAC (ethernet_<mac>_cable, or wifi_<mac>_...), the connected one with
# "active".  Fails unless there's exactly one.
cm_service() {
    _cmm=$(echo "$2" | tr -d ':' | tr 'A-F' 'a-f')
    connmanctl services 2>/dev/null | awk -v p="${1}_${_cmm}_" -v a="${3:-}" '
        { id = $NF; f = substr($0, 1, 3) }
        index(id, p) == 1 && (a == "" || f ~ /[OR]/) { print id; n++ }
        END { exit n == 1 ? 0 : 1 }'
}

# busctl on the system bus.  webOS 25 on a C2 keeps it at
# /var/run/dbus/system_bus_socket (/var/run is /tmp/var/run there), not where
# busctl looks, so it said "Failed to connect to bus"
cm_busctl() {
    if [ -z "${DBUS_SYSTEM_BUS_ADDRESS:-}" ] && [ ! -S /run/dbus/system_bus_socket ] && [ -S /var/run/dbus/system_bus_socket ]; then
        DBUS_SYSTEM_BUS_ADDRESS=unix:path=/var/run/dbus/system_bus_socket busctl --system "$@"
    else
        busctl --system "$@"
    fi
}

# cm_on OBJECT INTERFACE PROPERTY: a ConnMan property is true
cm_on() {
    cm_busctl call net.connman "$1" "$2" GetProperties 2>/dev/null | grep -q "\"$3\" b true"
}

# The TV's own Turn on via Wi-Fi setting: ConnMan's WOLWOWLMode, or webOS's
# setting for it (wolwowlOnOff) when busctl can't tell
wake_setting_on() {
    _wso=$(cm_busctl call net.connman / net.connman.Manager GetProperties 2>/dev/null)
    case "$_wso" in
        *'"WOLWOWLMode" b true'*) return 0 ;;
        *'"WOLWOWLMode" b false'*) return 1 ;;
    esac
    luna-send -n 1 luna://com.webos.settingsservice/getSystemSettings '{"category":"network","keys":["wolwowlOnOff"]}' 2>/dev/null | grep -q '"wolwowlOnOff"[[:space:]]*:[[:space:]]*"*true'
}

# Just before standby: hand over to Wi-Fi, when that's safe
wake_handoff() {
    [ -f "$WAKE_MARK" ] && return 0
    _wh="=== $(date) standby:"
    if ! is_usb_nic eth0 || [ -z "$(iface_ipv4 eth0)" ]; then
        echo "$_wh eth0 isn't a connected USB adapter, so nothing to hand over ==="; return 0
    fi
    _ww=""
    for _p in "$NET"/*; do
        _n=${_p##*/}
        is_wifi "$_n" && [ -n "$(iface_ipv4 "$_n")" ] && { _ww=$_n; break; }
    done
    if [ -z "$_ww" ]; then echo "$_wh Wi-Fi isn't connected, so the adapter stays connected ==="; return 0; fi
    if ! command -v connmanctl >/dev/null 2>&1; then
        echo "$_wh this webOS has no connmanctl, so the adapter stays connected ==="; return 0
    fi
    if ! wake_setting_on; then
        echo "$_wh network wake is off in the TV's settings, so the adapter stays connected ==="; return 0
    fi
    _us=$(cm_service ethernet "$(sysval "$NET/eth0/address")") || { echo "$_wh no single connection for the adapter, so it stays connected ==="; return 0; }
    _ws=$(cm_service wifi "$(sysval "$NET/$_ww/address")" active) || { echo "$_wh no single Wi-Fi connection, so the adapter stays connected ==="; return 0; }
    ( umask 077; echo "$_us $_ws" > "$WAKE_MARK" ) || return 0
    if ! connmanctl disconnect "$_us" > /dev/null 2>&1; then
        rm -f "$WAKE_MARK"
        echo "$_wh couldn't disconnect the adapter, so it stays connected ==="; return 0
    fi
    cm_busctl call net.connman /net/connman/technology/wifi net.connman.Technology SetProperty sv WOWL b true > /dev/null 2>&1
    echo "$_wh disconnected the adapter's network session, so Wi-Fi stays ready for wake ==="
}

# Awake again (or booted after a power cut in standby): connect the adapter
# again and put it back ahead of Wi-Fi.  Tries a few times (or TRIES), since
# the adapter can take a moment to come back after standby, and logs why
# each try that didn't work failed.
wake_restore() {
    [ -f "$WAKE_MARK" ] || return 0
    _wn=${1:-$WAKE_TRIES}
    _us="" _ws=""
    read -r _us _ws < "$WAKE_MARK" 2>/dev/null
    case "$_us$_ws" in ''|*[!A-Za-z0-9_]*) rm -f "$WAKE_MARK"; return 0 ;; esac
    _wt=0
    while [ "$_wt" -lt "$_wn" ]; do
        _wt=$((_wt + 1))
        _wy=""
        if [ ! -e "$NET/eth0" ]; then
            _wy="there's no eth0 yet"
        elif ! is_usb_nic eth0; then
            _wy="eth0 isn't the adapter yet"
        elif [ "$(sysval "$NET/eth0/carrier")" != 1 ]; then
            _wy="the adapter has no cable link yet"
        else
            _wc=""
            real_ipv4 eth0 > /dev/null || _wc=$(connmanctl connect "$_us" 2>&1) || _wc="connect failed: $(echo "$_wc" | head -n 1 | sed 's/[^ -~]//g' | cut -c1-120)"
            case "$_wc" in "connect failed: "*) ;; *) _wc="" ;; esac
            _wi=0
            while [ "$_wi" -lt "$WAKE_ADDR_SECS" ] && ! real_ipv4 eth0 > /dev/null; do sleep 1; _wi=$((_wi + 1)); done
            if real_ipv4 eth0 > /dev/null; then
                _wm=""
                connmanctl move-before "$_us" "$_ws" > /dev/null 2>&1 || _wm=", but couldn't put it ahead of Wi-Fi"
                rm -f "$WAKE_MARK"
                echo "=== $(date) awake: the adapter is connected again (try $_wt)$_wm ==="
                wake_wifi_ready
                return 0
            fi
            _wy="no address after ${WAKE_ADDR_SECS}s${_wc:+ ($_wc)}"
        fi
        echo "=== $(date) awake: try $_wt of $_wn: $_wy ==="
        [ "$_wt" -lt "$_wn" ] && sleep "$WAKE_RETRY_SECS"
    done
    echo "=== $(date) awake: couldn't connect the adapter again after $_wt tries.  Trying again at the next wake. ==="
    return 1
}

# wake_ip_clash WIFI: Wi-Fi has the adapter's address too (a fixed IP set on
# both, like a C2 with 192.168.50.96 on each), which breaks the TV's
# connection: traffic goes out either way at random.  Disconnect Wi-Fi.
wake_ip_clash() {
    _ca=$(iface_ipv4 eth0)
    _cb=$(iface_ipv4 "$1")
    [ -n "$_ca" ] && [ "${_ca%/*}" = "${_cb%/*}" ] || return 1
    _cw=$(cm_service wifi "$(sysval "$NET/$1/address")" active || cm_service wifi "$(sysval "$NET/$1/address")") && connmanctl disconnect "$_cw" > /dev/null 2>&1
    echo "=== $(date) Wi-Fi for wake: Wi-Fi has the adapter's address too (${_ca%/*}), which breaks the TV's connection, so Wi-Fi is disconnected.  Give Wi-Fi its own address in the TV's network settings. ==="
    return 0
}

# --wifi-wake needs Wi-Fi on and connected next to the adapter.  webOS on a
# C2 turned Wi-Fi off at boot while the cable was connected, and didn't join
# Wi-Fi on its own after it was turned on, so turn it on and join the network
# it already knows (its autoconnect one), keeping the adapter first.
wake_wifi_ready() {
    _wr="=== $(date) Wi-Fi for wake:"
    case "$(luna-send -n 1 luna://com.webos.service.wifi/getstatus '{}' 2>/dev/null)" in
        *'"serviceDisabled"'*)
            if wifi_set enabled; then echo "$_wr turned Wi-Fi on ==="
            else echo "$_wr couldn't turn Wi-Fi on ==="; return 1
            fi ;;
    esac
    _wl=""
    for _p in "$NET"/*; do
        _n=${_p##*/}
        case "$_n" in p2p*) continue ;; esac
        is_wifi "$_n" && { _wl=$_n; break; }
    done
    [ -n "$_wl" ] || { echo "$_wr no Wi-Fi interface ==="; return 1; }
    _wlm=$(sysval "$NET/$_wl/address" | tr -d ':' | tr 'A-F' 'a-f')
    _wsv="" _wt=0
    while [ "$_wt" -lt 30 ]; do
        if [ -n "$(iface_ipv4 "$_wl")" ]; then
            wake_ip_clash "$_wl" && return 1
            return 0
        fi
        _wsv=$(connmanctl services 2>/dev/null | awk -v p="wifi_${_wlm}_" '{ id = $NF; f = substr($0, 1, 3) } index(id, p) == 1 && f ~ /A/ { print id; exit }')
        [ -n "$_wsv" ] && break
        sleep 2
        _wt=$((_wt + 2))
    done
    [ -n "$_wsv" ] || { echo "$_wr no saved network to join, so join one in the TV's settings ==="; return 1; }
    connmanctl connect "$_wsv" > /dev/null 2>&1
    _wt=0
    while [ "$_wt" -lt 15 ] && [ -z "$(iface_ipv4 "$_wl")" ]; do sleep 1; _wt=$((_wt + 1)); done
    if [ -z "$(iface_ipv4 "$_wl")" ]; then echo "$_wr couldn't join the saved network ==="; return 1; fi
    wake_ip_clash "$_wl" && return 1
    real_ipv4 eth0 > /dev/null && _wus=$(cm_service ethernet "$(sysval "$NET/eth0/address")") && connmanctl move-before "$_wus" "$_wsv" > /dev/null 2>&1
    echo "$_wr joined the saved network, with the adapter still first ==="
}

# With Wi-Fi kept connected for wake, ConnMan can put Wi-Fi ahead of the
# adapter: it ranks a connection it has checked as online ahead of one that's
# only ready, so when Wi-Fi reconnects and passes its check, the default route
# moves to Wi-Fi (a C2 did, after Wi-Fi got its own address).  Put the
# adapter back first.  One "ip route" every WAKE_KEEP_SECS, nothing else
# unless Wi-Fi has taken over.
wake_keep_first() {
    wake_dhcp_retry
    [ -f "$WAKE_MARK" ] && return 0
    _kd=$(def_iface)
    [ -n "$_kd" ] && [ "$_kd" != eth0 ] && is_wifi "$_kd" || return 0
    # Only an adapter that works: one with just a 169.254 address would take
    # the TV's internet down with it
    is_usb_nic eth0 && real_ipv4 eth0 > /dev/null || return 0
    _kus=$(cm_service ethernet "$(sysval "$NET/eth0/address")") || return 0
    _kws=$(cm_service wifi "$(sysval "$NET/$_kd/address")" active) || return 0
    if connmanctl move-before "$_kus" "$_kws" > /dev/null 2>&1; then
        echo "=== $(date) Wi-Fi had taken over the connection, so the adapter is first again ==="
    fi
}

# adapter_first: after "Switch now" puts the adapter in as eth0, make it the
# TV's connection.  With
# Wi-Fi already connected and checked online, ConnMan can keep the internet
# on Wi-Fi even though the adapter is up with its own address (a 2022 UQ76
# after "Switch now", issue #27: the speed test ran over wlan0).  If the
# adapter has no address after a while, ask ConnMan to connect it.
adapter_first() {
    is_usb_nic eth0 && [ "$(sysval "$NET/eth0/carrier")" = 1 ] || return 0
    _fus=$(cm_service ethernet "$(sysval "$NET/eth0/address")") || _fus=""
    _ft=0
    while [ "$_ft" -lt "$ADDR_SECS" ] && ! real_ipv4 eth0 > /dev/null; do
        [ "$_ft" = $((ADDR_SECS / 2)) ] && [ -n "$_fus" ] && connmanctl connect "$_fus" > /dev/null 2>&1
        sleep 1
        _ft=$((_ft + 1))
    done
    if ! real_ipv4 eth0 > /dev/null; then
        _fd=$(def_iface)
        echo "The adapter has no address from the router yet${_fd:+, so the TV's internet stays on $_fd}."
        return 0
    fi
    _fd=$(def_iface)
    [ -n "$_fd" ] && [ "$_fd" != eth0 ] && is_wifi "$_fd" || return 0
    _fws=$(cm_service wifi "$(sysval "$NET/$_fd/address")" active) || return 0
    [ -n "$_fus" ] || return 0
    if connmanctl move-before "$_fus" "$_fws" > /dev/null 2>&1; then
        echo "Wi-Fi had the TV's internet, so the adapter is first now."
    else
        echo "Wi-Fi still has the TV's internet: couldn't put the adapter ahead of it."
    fi
}

# The adapter has a cable but only a 169.254 address: DHCP didn't answer when
# it connected.  After WAKE_DHCP_SECS, reconnect its session so it asks the
# router again, then at most every 5 times as long.  When to try next is
# kept in $WAKE_PID_FILE.dhcp.
wake_dhcp_retry() {
    [ -f "$WAKE_MARK" ] && return 0
    is_usb_nic eth0 && [ "$(sysval "$NET/eth0/carrier")" = 1 ] || return 0
    case "$(iface_ipv4 eth0)" in
        169.254.*) ;;
        *) rm -f "$WAKE_PID_FILE.dhcp"; return 0 ;;
    esac
    _dn=$(date +%s)
    _dt=$(cat "$WAKE_PID_FILE.dhcp" 2>/dev/null)
    case "$_dt" in ''|*[!0-9]*) echo $((_dn + WAKE_DHCP_SECS)) > "$WAKE_PID_FILE.dhcp"; return 0 ;; esac
    [ "$_dn" -ge "$_dt" ] || return 0
    echo $((_dn + WAKE_DHCP_SECS * 5)) > "$WAKE_PID_FILE.dhcp"
    _dus=$(cm_service ethernet "$(sysval "$NET/eth0/address")") || return 0
    _dold=$(iface_ipv4 eth0)
    connmanctl disconnect "$_dus" > /dev/null 2>&1
    sleep 1
    connmanctl connect "$_dus" > /dev/null 2>&1
    _dw=0
    while [ "$_dw" -lt 10 ] && ! real_ipv4 eth0 > /dev/null; do sleep 1; _dw=$((_dw + 1)); done
    _dnew=$(iface_ipv4 eth0)
    echo "=== $(date) the adapter had no address from the router (${_dold%/*}), so it asked again: ${_dnew%/*} ==="
}

# Follows the TV's power state through webOS's own power service, and hands
# over before standby and back on wake.  Subscribes again if luna-send ends.
# It hands over as soon as webOS says it's going to standby ("processing",
# like "Request Active Standby"): on a C2 the adapter and Wi-Fi were already
# down by the time the state itself said Active Standby.  Each change of
# state is logged, to see what a TV sends.
wake_watch() {
    command -v luna-send >/dev/null 2>&1 || { echo "No luna-send, so --wifi-wake can't follow standby."; return 0; }
    echo "Following standby for Wi-Fi wake."
    wake_wifi_ready
    ( while :; do sleep "$WAKE_KEEP_SECS"; wake_keep_first; done ) &
    echo $! > "$WAKE_PID_FILE.keep"
    _wf="${RUN_DIR:-/tmp}/lg-usb-2-eth0.power"
    while :; do
        rm -f "$_wf"
        mkfifo "$_wf" 2>/dev/null || { echo "Couldn't make $_wf, so --wifi-wake can't follow standby."; return 0; }
        luna-send -i luna://com.webos.service.tvpower/power/getPowerState '{"subscribe":true}' > "$_wf" 2>/dev/null &
        echo $! > "$WAKE_PID_FILE.luna"
        _plast=""
        while IFS= read -r _pl; do
            case "$_pl" in *'"state"'*) ;; *) continue ;; esac
            _ps=$(echo "$_pl" | sed -n 's/.*"state"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
            _pp=$(echo "$_pl" | sed -n 's/.*"processing"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
            if [ "$_ps|$_pp" != "$_plast" ]; then
                echo "=== $(date) power: $_ps${_pp:+ ($_pp)} ==="
                _plast="$_ps|$_pp"
            fi
            case "$_pp" in *Standby*|*Suspend*|*"Power Off"*|*"Power off"*) wake_handoff; continue ;; esac
            # "Active Standby" with something in progress, like "Screen On",
            # is the TV turning on (a C2 sends that as it wakes), not going
            # to standby: hand over only once nothing else is going on
            case "$_ps" in
                "Active Standby"|Suspend) [ -z "$_pp" ] && wake_handoff ;;
                Active|"Screen Saver"|"Screen Off") wake_restore ;;
            esac
        done < "$_wf"
        rm -f "$_wf" "$WAKE_PID_FILE.luna"
        sleep "${LGU2E_WAKE_RESUB:-10}"
    done
}

# --ipv6-off: IPv6 off on every interface but lo, for networks that give
# the TV IPv6 but don't carry it (#37).  Each switch's old value is noted the
# first time, for ipv6_restore.  Interfaces that appear later (an adapter
# plugged in) get it from "default".
ipv6_off() {
    [ -d "$IPV6_CONF" ] || return 0
    mkdir -p "${IPV6_MARK%/*}" 2>/dev/null
    for _vd in "$IPV6_CONF"/*; do
        _vn=${_vd##*/}
        case "$_vn" in all|lo|*[!A-Za-z0-9._-]*) continue ;; esac
        _vv=""
        { read -r _vv < "$_vd/disable_ipv6"; } 2>/dev/null
        case "$_vv" in 0) ;; *) continue ;; esac
        grep -q "^$_vn " "$IPV6_MARK" 2>/dev/null || echo "$_vn $_vv" >> "$IPV6_MARK"
        echo 1 > "$_vd/disable_ipv6" 2>/dev/null
    done
    return 0
}
# Put back the IPv6 switches ipv6_off changed
ipv6_restore() {
    [ -f "$IPV6_MARK" ] || return 0
    while read -r _vn _vv; do
        case "$_vn" in ''|all|*[!A-Za-z0-9._-]*) continue ;; esac
        case "$_vv" in 0|1) ;; *) continue ;; esac
        [ -e "$IPV6_CONF/$_vn/disable_ipv6" ] && echo "$_vv" > "$IPV6_CONF/$_vn/disable_ipv6" 2>/dev/null
    done < "$IPV6_MARK"
    rm -f "$IPV6_MARK"
    return 0
}

# --block-updates: close more of LG's firmware update path, on top of the
# Homebrew Channel's own Block system updates.  It never touches that
# setting, and only adds: webOS's own update switch turned off, every update
# server not already in /etc/hosts (so with the Homebrew Channel's block off,
# its four servers too, in a writable copy of /etc/hosts like the one it
# makes), and one firewall rule for the server the updater reaches by IP.
# All of it is undone by updates_unblock.
UPD_HOSTS="snu.lge.com su.lge.com su-ssl.lge.com su-dev.lge.com snu-dev.lge.com nsu.lge.com ngfts.lge.com"
UPD_IP=156.147.69.32
UPD_TAG="# lg-usb-2-eth0 block-updates"

# webOS's hidden update switch (support/softwareUpdateEnable): true, false,
# or nothing when it can't tell.  With it off, the updater skips its check.
upd_setting() {
    luna-send -n 1 luna://com.webos.settingsservice/getSystemSettings \
        '{"category":"support","keys":["softwareUpdateEnable"]}' 2>/dev/null |
        sed -nE 's/.*"softwareUpdateEnable":[[:space:]]*"?(true|false)"?.*/\1/p'
}
upd_set() {
    case "$(luna-send -n 1 luna://com.webos.settingsservice/setSystemSettings \
        "{\"category\":\"support\",\"settings\":{\"softwareUpdateEnable\":\"$1\"}}" 2>/dev/null)" in
        *'"returnValue":true'*|*'"returnValue": true'*) return 0 ;;
    esac
    return 1
}
# iptables, waiting for the xtables lock where this iptables can: while
# another tool (like FW Block) is using iptables, iptables 1.8.7 exits 4
# without -w, and a rule check reads as missing
IPT_W=unset
ipt() {
    if [ "$IPT_W" = unset ]; then
        _ih=$(iptables -h 2>&1)
        case "$_ih" in
            *"--wait -w [seconds]"*|*"--wait	-w [seconds]"*) IPT_W="-w 5" ;;
            *"--wait"*) IPT_W="-w" ;;
            *) IPT_W="" ;;
        esac
    fi
    # shellcheck disable=SC2086 # -w and its seconds, or nothing
    iptables $IPT_W "$@"
}
# Can this TV use firewall rules at all?  Some kernels have iptables but no
# ip_tables or filter table (a 2020 NANO91 on webOS 5, issue #62), and every
# rule there would read as missing forever
fw_usable() { command -v iptables >/dev/null 2>&1 && ipt -L OUTPUT -n >/dev/null 2>&1; }
upd_fw_rule() { ipt -C OUTPUT -d "$UPD_IP" -j DROP 2>/dev/null; }
# The update servers missing from /etc/hosts
# shellcheck disable=SC2086 # one word per host
upd_missing_hosts() { hosts_missing $UPD_HOSTS; }

# webOS's automatic updates setting (support/automaticUpdate): on, off, or
# nothing when it can't tell.  The updater reads it along with the update
# check switch: on, it installs an update it finds without asking.
upd_auto_setting() {
    luna-send -n 1 luna://com.webos.settingsservice/getSystemSettings \
        '{"category":"support","keys":["automaticUpdate"]}' 2>/dev/null |
        sed -nE 's/.*"automaticUpdate":[[:space:]]*"?([A-Za-z]+)"?.*/\1/p'
}
upd_auto_set() {
    case "$(luna-send -n 1 luna://com.webos.settingsservice/setSystemSettings \
        "{\"category\":\"support\",\"settings\":{\"automaticUpdate\":\"$1\"}}" 2>/dev/null)" in
        *'"returnValue":true'*|*'"returnValue": true'*) return 0 ;;
    esac
    return 1
}

# hosts_append TAG HOST...: block each HOST in /etc/hosts, in lines marked TAG.
# /etc/hosts is read-only unless something (like the Homebrew Channel's own
# block) put a writable copy over it.  Then do the same.
hosts_append() {
    _ht=$1; shift
    if ! ( : >> "$HOSTS_FILE" ) 2>/dev/null; then
        cp "$HOSTS_FILE" "$RUN_DIR/lg-usb-2-eth0.hosts" 2>/dev/null &&
            mount --bind "$RUN_DIR/lg-usb-2-eth0.hosts" "$HOSTS_FILE" 2>/dev/null
    fi
    ( : >> "$HOSTS_FILE" ) 2>/dev/null || return 1
    {
        # Glasshouse's ad block (github.com/rorygallagher2024/glasshouse)
        # mounts its own table over /etc/hosts and rewrites it when its
        # settings change, keeping other tools' blocks only below this
        # header, so ours go there
        if grep -q 'LG Ad & Telemetry Blackhole' "$HOSTS_FILE" 2>/dev/null &&
            ! grep -qx "$GLASSHOUSE_KEPT" "$HOSTS_FILE" 2>/dev/null; then
            printf '\n%s\n' "$GLASSHOUSE_KEPT"
        fi
        echo "$_ht"
        for _h in "$@"; do printf '0.0.0.0\t%s %s\n::\t%s %s\n' "$_h" "$_ht" "$_h" "$_ht"; done
    } >> "$HOSTS_FILE"
}
GLASSHOUSE_KEPT="# Kept from /etc/hosts, where other tools put them"
# hosts_remove TAG: take the lines marked TAG out of /etc/hosts, in place
# (it may be a bind mount that can't be replaced)
hosts_remove() {
    grep -q "$1" "$HOSTS_FILE" 2>/dev/null || return 0
    # grep finding no other lines (a hosts file with only these) isn't a failure
    mkdir -p "$RUN_DIR" 2>/dev/null
    { grep -v "$1" "$HOSTS_FILE" 2>/dev/null; true; } > "$RUN_DIR/lg-usb-2-eth0.hosts.new" &&
        cat "$RUN_DIR/lg-usb-2-eth0.hosts.new" > "$HOSTS_FILE" 2>/dev/null
    rm -f "$RUN_DIR/lg-usb-2-eth0.hosts.new"
}
# hosts_missing HOST...: the ones not blocked in /etc/hosts yet
hosts_missing() {
    for _h in "$@"; do
        grep -Eq "^[^#]*[[:space:]]$_h([[:space:]]|#|$)" "$HOSTS_FILE" 2>/dev/null || printf '%s ' "$_h"
    done
}

# Other update blockers on the same TV, so the two settings below are never
# turned back on, or saved wrong, while another one still wants them off.
# FW Block (github.com/ohmybahgosh/WEBOS-FW-BLOCK) blocks when its settings
# say BLOCK=1 and its startup hook is there, and keeps the originals it saved
# in switch.orig (true/false) and auto.orig (on/off).
FWB_DIR="${LGU2E_ROOT}/var/lib/webosbrew/webos-fw-block"
FWB_HOOK="${LGU2E_ROOT}/var/lib/webosbrew/init.d/50-webos-fw-block"
fwb_blocking() {
    { [ -e "$FWB_HOOK" ] || [ -L "$FWB_HOOK" ]; } && grep -qx 'BLOCK=1' "$FWB_DIR/settings" 2>/dev/null
}
# fwb_orig FILE A B: FW Block's saved original, if it's blocking and the
# value is A or B
fwb_orig() {
    fwb_blocking || return 0
    _fo=$(head -n 1 "$FWB_DIR/$1" 2>/dev/null)
    { [ "$_fo" = "$2" ] || [ "$_fo" = "$3" ]; } && echo "$_fo"
    return 0
}
# The Homebrew Channel keeps webOS's update check off too once its Block
# system updates sets softwareUpdateEnable (webos-homebrew-channel PR #264,
# released in 0.8.0):
# its flag is on and its service mentions the setting
hbc_keeps_check() {
    [ -e "${LGU2E_ROOT}/var/luna/preferences/webosbrew_block_updates" ] || return 1
    _hs="${LGU2E_ROOT}${HBC_DIR}"
    grep -qs softwareUpdateEnable "$_hs/startup.sh" "$_hs"/*.js
}
# Who else keeps the update check off: fwblock, hbc or nothing
upd_kept_by() {
    if fwb_blocking; then echo fwblock; elif hbc_keeps_check; then echo hbc; fi
    return 0
}
# mark_write FILE VALUE: save a value whole or not at all
mark_write() {
    printf '%s\n' "$2" > "$1.new" 2>/dev/null && [ "$(cat "$1.new" 2>/dev/null)" = "$2" ] && mv -f "$1.new" "$1" && return 0
    rm -f "$1.new"
    return 1
}
updates_block() {
    _ua=$(upd_auto_setting)
    # Remember what it was, once, so turning the option off restores it.  If
    # FW Block turned it off first, its saved original is the real one.
    if [ ! -f "$UPD_AUTO_MARK" ]; then
        _oa=$(fwb_orig auto.orig on off)
        _oa=${_oa:-$_ua}
        [ -n "$_oa" ] && mark_write "$UPD_AUTO_MARK" "$_oa"
    fi
    if [ -n "$_ua" ] && [ "$_ua" != off ]; then
        if upd_auto_set off; then echo "Turned webOS's automatic updates off."; else echo "Could not turn webOS's automatic updates off."; fi
    fi
    _us=$(upd_setting)
    if [ ! -f "$UPD_MARK" ]; then
        _os=$(fwb_orig switch.orig true false)
        _os=${_os:-$_us}
        [ -n "$_os" ] && mark_write "$UPD_MARK" "$_os"
    fi
    if [ "$_us" != false ]; then
        if upd_set false; then echo "Turned webOS's update check off."; else echo "Could not turn webOS's update check off."; fi
    fi
    # An update that was already found or downloaded
    rm -f "$SWUPDATE_DIR/Image_Update_Info.xml" "$SWUPDATE_DIR/Package_Update_Info.xml" 2>/dev/null
    _miss=$(upd_missing_hosts)
    if [ -n "$_miss" ]; then
        # shellcheck disable=SC2086 # one word per host
        if hosts_append "$UPD_TAG" $_miss; then
            echo "Blocked update servers in $HOSTS_FILE: $_miss"
            [ -e "${LGU2E_ROOT}/var/luna/preferences/webosbrew_block_updates" ] ||
                echo "The Homebrew Channel's Block system updates is off, so its servers are blocked here too."
        else
            echo "Could not add update servers to $HOSTS_FILE."
        fi
    fi
    if fw_usable && ! upd_fw_rule; then
        if ipt -I OUTPUT -d "$UPD_IP" -j DROP 2>/dev/null; then echo "Blocked $UPD_IP, which the updater reaches by IP."; else echo "Could not block $UPD_IP."; fi
    fi
    if [ "$BLOCK_PHONE" = 1 ]; then phone_block "${1:-now}"; else phone_unblock; fi
    return 0
}

# Puts the two settings back only when nothing else wants them off, and
# keeps a saved value until it's really back (or left off on purpose), so
# turning the block off again tries again.  Returns 1 when a setting
# couldn't be put back.
updates_unblock() {
    _uf=0
    if [ -f "$UPD_AUTO_MARK" ]; then
        _wa=$(cat "$UPD_AUTO_MARK" 2>/dev/null)
        case "$_wa" in
            ''|off) rm -f "$UPD_AUTO_MARK" ;;
            *)  if fwb_blocking; then
                    echo "webOS's automatic updates stay off: FW Block keeps them off."
                    rm -f "$UPD_AUTO_MARK"
                elif upd_auto_set "$_wa"; then
                    rm -f "$UPD_AUTO_MARK"
                else
                    echo "Could not turn webOS's automatic updates back on.  Turning the block off again tries again."
                    _uf=1
                fi ;;
        esac
    fi
    if [ -f "$UPD_MARK" ]; then
        _was=$(cat "$UPD_MARK" 2>/dev/null)
        _kb=$(upd_kept_by)
        if [ "$_was" != true ]; then
            rm -f "$UPD_MARK"
        elif [ "$_kb" = fwblock ]; then
            echo "webOS's update check stays off: FW Block keeps it off."
            rm -f "$UPD_MARK"
        elif [ "$_kb" = hbc ]; then
            echo "webOS's update check stays off: the Homebrew Channel's Block system updates keeps it off."
            rm -f "$UPD_MARK"
        elif upd_set true; then
            rm -f "$UPD_MARK"
        else
            echo "Could not turn webOS's update check back on.  Turning the block off again tries again."
            _uf=1
        fi
    fi
    hosts_remove "$UPD_TAG"
    phone_unblock
    if fw_usable; then
        while upd_fw_rule; do ipt -D OUTPUT -d "$UPD_IP" -j DROP 2>/dev/null || break; done
    fi
    return "$_uf"
}

# What's missing from the block now: any of "check" (webOS's update check is
# on again), "auto" (its automatic updates are on again), "hosts",
# "firewall", "download" (an update was found or downloaded).  Changes nothing.
upd_gaps() {
    _ug=""
    [ "$(upd_setting)" = true ] && _ug="check"
    case "$(upd_auto_setting)" in ''|off) ;; *) _ug="$_ug auto" ;; esac
    [ -n "$(upd_missing_hosts)" ] && _ug="$_ug hosts"
    fw_usable && ! upd_fw_rule && _ug="$_ug firewall"
    [ "$BLOCK_PHONE" = 1 ] && phone_open && _ug="$_ug phone"
    { [ -e "$SWUPDATE_DIR/Image_Update_Info.xml" ] || [ -e "$SWUPDATE_DIR/Package_Update_Info.xml" ]; } && _ug="$_ug download"
    echo "${_ug# }"
}
# The update server flag webOS's updater has set, if any (see UPD_FLAG_DIR):
# for the report only, since the block covers every one
upd_server_switch() {
    for _uf in Network Test Origin SDP; do
        [ -e "$UPD_FLAG_DIR/.nsuServerType$_uf" ] && { echo "$_uf"; return 0; }
    done
    return 0
}
# Packets the firewall rule has stopped since boot
upd_fw_hits() {
    ipt -L OUTPUT -n -v -x 2>/dev/null | awk -v ip="$UPD_IP" '$3 == "DROP" && $9 == ip { print $1; exit }'
}
upd_stat_get() { sed -n "s/^$1=//p" "$UPD_STATS" 2>/dev/null | head -n 1; }
upd_stat_set() {
    mkdir -p "${UPD_STATS%/*}" 2>/dev/null
    { grep -v "^$1=" "$UPD_STATS" 2>/dev/null; echo "$1=$2"; } > "$UPD_STATS.new" && mv -f "$UPD_STATS.new" "$UPD_STATS"
}

# The updater checks once right after every real start, about 23 seconds in,
# before anything the Homebrew Channel starts can block it, and the update
# settings can't stop that check (found on a C2 by FW Block 1.3.0).  Only a
# block on the router can.  When it got through, its log has the update's
# address: "( 28.812...) [tNsuMainTask] ... IMAGE_URL: ...", and the version
# in "IMAGE_NAME: ...-43.21.94_...".  upd_leak_info prints "SECONDS VERSION".
UPD_LOG="${LGU2E_ROOT}/var/log/update.log"
upd_leak_info() {
    [ -f "$UPD_LOG" ] || return 0
    _ll=$(grep -m 1 'IMAGE_URL: ' "$UPD_LOG" 2>/dev/null) || return 0
    _ls=$(echo "$_ll" | sed -n 's/^( *\([0-9][0-9]*\)\.[0-9]*).*/\1/p')
    _lv=$(grep -m 1 'IMAGE_NAME: ' "$UPD_LOG" 2>/dev/null | sed -n 's/.*IMAGE_NAME: .*-\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)_.*/\1/p')
    echo "${_ls:-?} ${_lv:-?}"
}
upd_this_boot() {
    if [ -n "${LGU2E_BOOT_ID:-}" ]; then echo "$LGU2E_BOOT_ID"; else cat "${LGU2E_ROOT}/proc/sys/kernel/random/boot_id" 2>/dev/null; fi
}
# Once per start: if the check got through, say so in the log and status,
# and delete what it found so no prompt waits for it
upd_leak_check() {
    _lb=$(upd_this_boot)
    [ -n "$_lb" ] && [ "$(upd_stat_get leakBoot)" != "$_lb" ] || return 0
    _li=$(upd_leak_info)
    [ -n "$_li" ] || return 0
    upd_stat_set leakBoot "$_lb"
    upd_stat_set leak "$_li"
    echo "=== $(date) LG's update check at the start of the TV got through ${_li%% *}s in, before the block could start, and was offered ${_li#* }.  Removed what it found.  Only blocking LG's update servers on your router stops this check. ==="
    rm -f "$SWUPDATE_DIR/Image_Update_Info.xml" "$SWUPDATE_DIR/Package_Update_Info.xml" 2>/dev/null
    return 0
}

# The watch loop's check, every UPD_EVERY seconds: put back anything that
# undid the block, and count the updater's tries the firewall stopped (a
# try is new packets since the last check: one try sends several).
upd_watch() {
    _gw=$(upd_gaps)
    if [ -n "$_gw" ]; then
        _nw=$(date +%s)
        case " $_gw " in
            *" download "*)
                echo "=== $(date) webOS had found a firmware update.  Removed it before it could install. ==="
                upd_stat_set found "$_nw" ;;
        esac
        _gu=$(echo " $_gw " | sed 's/ download / /; s/^ *//; s/ *$//')
        if [ -n "$_gu" ]; then
            echo "=== $(date) the update block was partly undone ($_gu).  Putting it back. ==="
            upd_stat_set fixed "$_nw"
            upd_stat_set fixedWhat "$(echo "$_gu" | tr ' ' ,)"
        fi
        updates_block
    fi
    _hw=$(upd_fw_hits)
    case "$_hw" in ''|*[!0-9]*) return 0 ;; esac
    _pw=$(cat "$UPD_HITS" 2>/dev/null)
    case "$_pw" in ''|*[!0-9]*) _pw=0 ;; esac
    # Fewer than last time: the rule was put back, so its count started over
    [ "$_hw" -lt "$_pw" ] && _pw=0
    if [ "$_hw" -gt "$_pw" ]; then
        _tw=$(upd_stat_get tries)
        case "$_tw" in ''|*[!0-9]*) _tw=0 ;; esac
        upd_stat_set tries $((_tw + 1))
        upd_stat_set last "$(date +%s)"
        echo "=== $(date) stopped the updater reaching LG by IP ($((_hw - _pw)) packets). ==="
    fi
    echo "$_hw" > "$UPD_HITS" 2>/dev/null
    return 0
}

# --block-remote-support: LG Remote Support's servers.  During a remote
# support session, LG's remotediag can start an update with a download
# address it hands over itself, which skips the update check the update
# block stops.  Found in the C2's firmware (/usr/sbin/remotediag), and the
# same on webOS 26.  While blocked, LG support can't connect to the TV.
RS_HOSTS="rone-tv-aic.lge.com rone-tv-cic.lge.com rone-tv-eic.lge.com rone-tv-kic.lge.com rone-tv-saic.lge.com rone-aic.lge.com rone-eic.lge.com rone-kic.lge.com rone-saic.lge.com"
RS_IPS="165.244.62.249 165.244.99.174"
RS_TAG="# lg-usb-2-eth0 block-remote-support"
# shellcheck disable=SC2086 # one word per host
rs_missing_hosts() { hosts_missing $RS_HOSTS; }
# The remote support addresses without their firewall rule
rs_missing_ips() {
    fw_usable || return 0
    for _ri in $RS_IPS; do ipt -C OUTPUT -d "$_ri" -j DROP 2>/dev/null || printf '%s ' "$_ri"; done
}
# Is any remote support firewall rule there?
rs_any_rule() {
    fw_usable || return 1
    for _ri in $RS_IPS; do ipt -C OUTPUT -d "$_ri" -j DROP 2>/dev/null && return 0; done
    return 1
}
rs_block() {
    _rm=$(rs_missing_hosts)
    if [ -n "$_rm" ]; then
        # shellcheck disable=SC2086 # one word per host
        if hosts_append "$RS_TAG" $_rm; then echo "Blocked LG Remote Support's servers in $HOSTS_FILE."; else echo "Could not add LG Remote Support's servers to $HOSTS_FILE."; fi
    fi
    for _ri in $(rs_missing_ips); do
        if ipt -I OUTPUT -d "$_ri" -j DROP 2>/dev/null; then echo "Blocked $_ri, an LG Remote Support server."; else echo "Could not block $_ri."; fi
    done
    return 0
}
rs_unblock() {
    hosts_remove "$RS_TAG"
    if fw_usable; then
        for _ri in $RS_IPS; do
            while ipt -C OUTPUT -d "$_ri" -j DROP 2>/dev/null; do ipt -D OUTPUT -d "$_ri" -j DROP 2>/dev/null || break; done
        done
    fi
    return 0
}
# What's missing from the remote support block: "hosts", "firewall"
rs_gaps() {
    _rg=""
    [ -n "$(rs_missing_hosts)" ] && _rg="hosts"
    [ -n "$(rs_missing_ips)" ] && _rg="$_rg firewall"
    echo "${_rg# }"
}
# The watch loop's check for it, with the update block's
# The first server the update and Remote Support blocks keep in /etc/hosts
# that has no line there now, or nothing.  One read of the file, no luna.
hosts_kept_missing() {
    _hk=""
    [ "$BLOCK_UPDATES" = 1 ] && _hk="$UPD_HOSTS"
    [ "$BLOCK_RS" = 1 ] && _hk="$_hk $RS_HOSTS"
    [ -n "$_hk" ] || return 0
    awk -v want="$_hk" 'BEGIN { n = split(want, w, " ") }
        { sub(/#.*/, ""); for (i = 2; i <= NF; i++) have[$i] = 1 }
        END { for (i = 1; i <= n; i++) if (!(w[i] in have)) { print w[i]; exit } }' "$HOSTS_FILE" 2>/dev/null
    return 0
}
rs_watch() {
    _rw=$(rs_gaps)
    [ -n "$_rw" ] || return 0
    echo "=== $(date) the LG Remote Support block was partly undone ($_rw).  Putting it back. ==="
    rs_block
}

# A paired phone app can still ask the update service to update: the
# gateway's file still lists a call that needs the update permission.
# Only an LG-signed app (ThinQ) gets that permission, and it makes the TV
# download the firmware from the phone, so hosts and firewall rules don't
# reach it.
phone_open() { [ -f "$SSG_IF" ] && grep -q UPDATE_FROM_REMOTE_APP "$SSG_IF"; }
phone_ours() { [ -f "$SSG_MARK" ]; }
# phone_block WHEN: WHEN is boot (before the gateway starts) or now (it
# already read the file, so from the next TV start).  Skipped when the file
# isn't there, or something (like FW Block) already put a copy over it.
phone_block() {
    phone_open || return 0
    mkdir -p "$RUN_DIR" 2>/dev/null
    # Only the read-only calls the original has, as they are there
    {
        printf '{\n\t"service": "com.webos.service.update",\n\t"methods": [\n'
        _ps=""
        for _pm in getCurrentSWInformation getVersion; do
            grep -q "\"/$_pm\"" "$SSG_IF" || continue
            printf '%s\t\t{"path": "/%s", "requiredPermissions": ["READ_UPDATE_INFO"]}' "$_ps" "$_pm"
            _ps=',
'
        done
        printf '\n\t]\n}\n'
    } > "$SSG_COPY" || { echo "Could not stop phone apps from starting an update."; return 1; }
    if [ -n "${LGU2E_NOMOUNT:-}" ]; then
        # The tests, which can't mount: swap the file's contents instead
        cp "$SSG_IF" "$SSG_COPY.orig" && cat "$SSG_COPY" > "$SSG_IF" || return 1
    else
        mount --bind "$SSG_COPY" "$SSG_IF" 2>/dev/null || { echo "Could not stop phone apps from starting an update."; return 1; }
    fi
    echo "${1:-now}" > "$SSG_MARK"
    if [ "${1:-now}" = boot ]; then
        echo "Blocked phone apps from starting a firmware update."
    else
        echo "Blocked phone apps from starting a firmware update, from the next TV start.  Casting and the phone remote keep working."
    fi
}
phone_unblock() {
    phone_ours || return 0
    if [ -n "${LGU2E_NOMOUNT:-}" ]; then
        cat "$SSG_COPY.orig" > "$SSG_IF" || return 1
    else
        umount "$SSG_IF" 2>/dev/null || { echo "Could not undo the phone app block."; return 1; }
    fi
    rm -f "$SSG_MARK" "$SSG_COPY" "$SSG_COPY.orig"
    echo "Phone apps can start an update again from the next TV start."
}
# What the phone app route is now: blocked, next (blocked from the next TV
# start), other (something else blocked it, like FW Block), open, or none
# (this firmware has no such file)
phone_state() {
    if phone_ours; then
        [ "$(cat "$SSG_MARK" 2>/dev/null)" = boot ] && echo blocked || echo next
    elif [ ! -f "$SSG_IF" ]; then echo none
    elif phone_open; then echo open
    elif [ "$(cat "${LGU2E_ROOT}/tmp/webos-fw-block/phone" 2>/dev/null)" = now ]; then echo next
    else echo other
    fi
}

# The download guard.  The block stops every way webOS finds an update,
# but if a download starts anyway (a route nobody knows of yet), this
# cancels it.  It only asks the updater while one of its working files is
# there, so the updater isn't woken up for nothing.  An install is only
# noted (stopping one could break the TV), and a USB update, which someone
# started on purpose, is left alone.
upd_busy() { [ -e "$NSU_RUNNING" ] || [ -e "$UPD_INPROG" ] || [ -e "$USB_RUNNING" ]; }
upd_status() {
    luna-send -n 1 -w 5000 luna://com.webos.service.update/getStatus '{}' < /dev/null 2>/dev/null |
        sed -n 's/.*"status":[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}
dl_guard() {
    if ! upd_busy; then rm -f "$GUARD_SEEN"; return 0; fi
    [ -e "$USB_RUNNING" ] && return 0
    _gs=$(upd_status)
    case "$_gs" in
        *download*)
            luna-send -n 1 -w 5000 luna://com.webos.service.update/cancelUpdate '{}' < /dev/null > /dev/null 2>&1
            rm -f "$SWUPDATE_DIR/Image_Update_Info.xml" "$SWUPDATE_DIR/Package_Update_Info.xml" 2>/dev/null
            _gn=$(upd_stat_get cancelled)
            case "$_gn" in ''|*[!0-9]*) _gn=0 ;; esac
            upd_stat_set cancelled $((_gn + 1))
            upd_stat_set lastCancel "$(date +%s)"
            echo "=== $(date) stopped a firmware download ($_gs). ==="
            toast dl-stopped ;;
        install*)
            if [ "$(cat "$GUARD_SEEN" 2>/dev/null)" != installing ]; then
                echo installing > "$GUARD_SEEN"
                echo "=== $(date) a firmware update is installing.  Stopping it could break the TV, so it was left alone. ==="
            fi ;;
    esac
    return 0
}

# link_event KIND [DETAIL]: note the cable link or the adapter changing, for
# the connection history.  Keeps the last 50.
link_event() {
    mkdir -p "${LINK_LOG%/*}" 2>/dev/null
    { tail -n 49 "$LINK_LOG" 2>/dev/null; echo "$(date +%s) $1${2:+ $2}"; } > "$LINK_LOG.new" && mv -f "$LINK_LOG.new" "$LINK_LOG"
}

# ethtool, if the TV has it (Entware puts it in /opt/sbin)
eee_tool() {
    for _et in "${LGU2E_ROOT}/opt/sbin/ethtool" "${LGU2E_ROOT}/opt/bin/ethtool"; do
        [ -x "$_et" ] && { echo "$_et"; return 0; }
    done
    # On the PATH too, but not under a test root (a build machine has its own)
    [ -z "${LGU2E_ROOT}" ] && command -v ethtool 2>/dev/null
}
# --eee-off: Energy Efficient Ethernet off on eth0, if it's the adapter, the
# driver supports it and it's on.  Quiet when there's nothing to do.
eee_off() {
    _et=$(eee_tool) || return 0
    [ -e "$NET/eth0" ] || return 0
    _es=$("$_et" --show-eee eth0 2>/dev/null) || return 0
    case "$_es" in *"EEE status: enabled"*) ;; *) return 0 ;; esac
    if "$_et" --set-eee eth0 eee off 2>/dev/null; then
        echo "Turned Energy Efficient Ethernet off on eth0."
    else
        echo "Could not turn Energy Efficient Ethernet off on eth0 (its driver may not allow it)."
    fi
}
# Is the TV on (not going to or in standby)?  Yes when it can't tell.
tv_is_on() {
    command -v luna-send >/dev/null 2>&1 || return 0
    _po=$(luna-send -n 1 luna://com.webos.service.tvpower/power/getPowerState '{}' 2>/dev/null)
    case "$_po" in *'"state"'*) ;; *) return 0 ;; esac
    case "$_po" in *'"processing"'*Standby*|*'"processing"'*Suspend*|*'"processing"'*ower*ff*) return 1 ;; esac
    case "$_po" in *'"state"'*'"Active"'*|*'"Screen Saver"'*|*'"Screen Off"'*) return 0 ;; esac
    return 1
}

# The cable link on eth0 changing, seen by the watch loop: a drop goes into
# the connection history (not one from standby, which turns the adapter off),
# and so does its coming back, with how long it was gone and its speed.
link_seen() {
    if [ "$1" = 0 ]; then
        if tv_is_on; then
            LINK_LOST=1 LINK_LOST_AT=$2
            echo "=== $(date) eth0 lost its cable link ==="
            link_event lost
        else
            LINK_LOST="" LINK_LOST_AT=""
        fi
    elif [ -n "$LINK_LOST" ]; then
        _lsp=$(sysval "$NET/eth0/speed" 2>/dev/null)
        case "$_lsp" in ''|-1|*[!0-9]*) _lsp="" ;; esac
        _ldur=""
        [ -n "$2" ] && [ -n "$LINK_LOST_AT" ] && _ldur=$(($2 - LINK_LOST_AT))
        echo "=== $(date) eth0 has its cable link back${_ldur:+ after ${_ldur}s}${_lsp:+, at $_lsp Mbit/s} ==="
        link_event back "${_ldur:--} ${_lsp:--}"
        LINK_LOST="" LINK_LOST_AT=""
        [ "$EEE_OFF" = 1 ] && eee_off
        # webOS pops its "Wired Connection" toast on every reconnect too
        [ "$HIDE_WIRED_TOAST" = 1 ] && ( hide_wired_toast ) &
    fi
}

# A short TCP fetch bound to eth0, to tell a working connection from one where
# ping and DHCP answer but TCP and DNS are dead.  Bound to eth0 with
# --interface so it tests the cable even when webOS has moved the default route
# to Wi-Fi while eth0 is dead.  Same endpoints as the connection check.
eth0_tcp_ok() {
    case "$(curl -s -o /dev/null --max-time 4 --interface eth0 -w '%{http_code}' "$NET_CHECK_URL" 2>/dev/null)" in
        204|200) return 0 ;;
    esac
    case "$(curl -s -o /dev/null --max-time 4 --interface eth0 -w '%{http_code}' "$SPEED_URL/__down?bytes=0" 2>/dev/null)" in
        200) return 0 ;;
    esac
    return 1
}

# After a standby wake the kernel resets the USB device, but the 4.4.84
# ax88179_178a driver's resume doesn't run the full reset, so checksum offload
# stays off: ping and DHCP still answer while TCP and DNS are dead, until the
# interface is reopened (issue #102).  When the link comes back on that driver
# and eth0 can't make a TCP connection of its own, take it down and up to run
# the full reset.  Only for that driver, only when it's really dead (so a
# normal reconnect is untouched), and at most twice.
ax88179_wake_fix() {
    [ "$(nic_driver eth0)" = ax88179_178a ] || return 0
    [ -n "$(iface_ipv4 eth0)" ] || return 0
    eth0_tcp_ok && return 0
    _wset=${LGU2E_WAKE_RESET_SECS:-4}
    _wk=0
    while [ "$_wk" -lt 2 ]; do
        _wk=$((_wk + 1))
        echo "=== $(date) eth0 is up but TCP is dead after wake: resetting ax88179_178a (try $_wk) ==="
        ip link set dev eth0 down 2>/dev/null
        sleep 1
        ip link set dev eth0 up 2>/dev/null
        sleep "$_wset"
        if eth0_tcp_ok; then
            echo "=== $(date) eth0 is back online over the cable ==="
            return 0
        fi
    done
    echo "=== $(date) eth0 still can't make a connection after resetting it ==="
}

# EEE on eth0: on, off, or nothing when it can't tell
eee_state() {
    _et=$(eee_tool) || return 0
    case "$("$_et" --show-eee eth0 2>/dev/null)" in
        *"EEE status: enabled"*) echo on ;;
        *"EEE status: disabled"*|*"EEE status: not supported"*) echo off ;;
    esac
}

# Runs after boot when --watch, --wifi-fallback, --ipv6-off, --block-updates
# or --eee-off is on, or when a --module driver is in use.  With a driver: if
# the adapter comes back on cdc_ncm (TV standby can reset USB), move it over
# again.  With --watch: also follow plug and unplug.  With --wifi-fallback:
# Wi-Fi as a backup for the cable.  With --block-updates: check the block is
# still in place every UPD_EVERY seconds.  Always: note the cable link coming
# and going, for the connection history.
# The app's folder, when the boot hook runs the app's own copy of the
# script (set up from the app).  Empty otherwise.
hook_app_dir() {
    _hl=$(readlink "$HOOK" 2>/dev/null)
    case "$_hl" in */usr/palm/applications/"$APP_ID"/*) echo "${_hl%%/usr/palm/applications/*}/usr/palm/applications/$APP_ID" ;; esac
}
# webOS runs nothing when an app is removed, so the background job looks
# for the app's folder now and then.  Gone on three checks APP_GONE_SECS
# apart (an app update replaces it, which takes a few seconds), it undoes
# everything, like 'uninstall', and stops.
app_removed() {
    [ -n "$1" ] || return 1
    _ag=0
    while [ "$_ag" -lt 3 ]; do
        [ -d "$1" ] && return 1
        _ag=$((_ag + 1))
        [ "$_ag" -lt 3 ] && sleep "$APP_GONE_SECS"
    done
    return 0
}
app_removed_cleanup() {
    echo "=== $(date) the app was removed, so everything it set up is undone ==="
    stop_wake
    # Nothing blocks again while this undoes it
    BLOCK_UPDATES=0 BLOCK_RS=0 STOP_DL=0 WATCH=0 WIFI_FALLBACK=0 IPV6_OFF=0 EEE_OFF=0 HIDE_WIRED_TOAST=0
    if ! undo_changes; then
        echo "=== $(date) not everything could be put back.  Trying again at the next check. ==="
        return 0
    fi
    conf_lock
    rm -f "$HOOK" "$DISABLED_HOOK" "$OLD_DISABLED_HOOK" "$HOOK.new" "$CONF"
    conf_unlock
    purge_data
    rm -f "$PID_FILE"
    exit 0
}
watch_run() {
    _appd=$(hook_app_dir)
    if [ "$WATCH" = 1 ]; then
        echo "Watching for the adapter (every ${WATCH_EVERY}s)."
    elif [ -n "$DRIVER" ]; then
        echo "Keeping the adapter on $DRIVER (checking every ${WATCH_EVERY}s)."
    fi
    if [ "$WIFI_FALLBACK" = 1 ]; then
        echo "Turning Wi-Fi on if eth0 has no cable link for ${WIFI_GRACE}s."
    fi
    [ "$IPV6_OFF" = 1 ] && echo "Keeping IPv6 off."
    [ "$BLOCK_UPDATES" = 1 ] && echo "Checking the update block every ${UPD_EVERY}s."
    [ "$BLOCK_RS" = 1 ] && echo "Checking the LG Remote Support block every ${UPD_EVERY}s."
    [ "$BLOCK_UPDATES" = 1 ] && [ "$STOP_DL" = 1 ] && echo "Stopping firmware downloads (checking every ${GUARD_EVERY}s)."
    _skip=""
    _last=""
    _down=0
    _up=0
    _wifi_tried=""
    _wifi_on=""
    [ -f "$WIFI_MARK" ] && _wifi_on=1
    _clock=0 _stall=0 _prx="" _ptx="" _last_reset="" _uc=0 _gq=0 _ac=0 _pcar="" _hq=0 _hf=$HOSTS_FIX_MIN _hbf=""
    [ -e "${LGU2E_ROOT}/var/luna/preferences/webosbrew_block_updates" ] && _hbf=1
    LINK_LOST="" LINK_LOST_AT=""
    { read -r _pcar < "$NET/eth0/carrier"; } 2>/dev/null
    _pcc=""
    { read -r _pcc < "$NET/eth0/carrier_changes"; } 2>/dev/null
    while :; do
        sleep "$WATCH_EVERY"
        _clock=$((_clock + WATCH_EVERY))
        # The cable link coming and going: one sysfs read, and the uptime
        # (another) only when it changed
        _lc=""
        { read -r _lc < "$NET/eth0/carrier"; } 2>/dev/null
        if [ -n "$_lc" ] && [ -n "$_pcar" ] && [ "$_lc" != "$_pcar" ]; then
            _ut=""
            { read -r _ut _ < "${LGU2E_ROOT}/proc/uptime"; } 2>/dev/null
            link_seen "$_lc" "${_ut%%.*}"
        fi
        # A standby wake can leave the ax88179_178a adapter up but with dead
        # TCP (#102).  The link drop on wake is short, so watch carrier_changes
        # (a counter, so a drop between polls can't be missed) rather than the
        # polled carrier, and let ax88179_wake_fix probe over eth0 itself.
        _cc=""
        { read -r _cc < "$NET/eth0/carrier_changes"; } 2>/dev/null
        if [ -n "$_cc" ] && [ "$_cc" != "$_pcc" ] && [ "$_lc" = 1 ] && tv_is_on; then
            ax88179_wake_fix
        fi
        _pcc=$_cc
        # The adapter dropped off USB (see quick_back): catch it coming back
        if [ -n "$DRIVER" ] && [ "$_pcar" = 1 ] && [ "$_lc" != 1 ] && tv_is_on && quick_back; then
            _pcar=0
            continue
        fi
        _pcar=$_lc
        if [ "$BLOCK_UPDATES" = 1 ] || [ "$BLOCK_RS" = 1 ]; then
            _uc=$((_uc + WATCH_EVERY))
            if [ "$_uc" -ge "$UPD_EVERY" ]; then
                _uc=0
                [ "$BLOCK_UPDATES" = 1 ] && upd_watch
                [ "$BLOCK_RS" = 1 ] && rs_watch
            fi
            # A blocked server's hosts line gone between those checks: put
            # the blocks back now, at most every HOSTS_FIX_MIN seconds
            _hq=$((_hq + WATCH_EVERY))
            _hf=$((_hf + WATCH_EVERY))
            if [ "$_hq" -ge "$HOSTS_EVERY" ]; then
                _hq=0
                # The Homebrew Channel's Block system updates switched: from
                # 0.8.0, switching it off turns webOS's update check back on,
                # so check the update block now (one file test)
                _hbn=""
                [ -e "${LGU2E_ROOT}/var/luna/preferences/webosbrew_block_updates" ] && _hbn=1
                if [ "$_hbn" != "$_hbf" ]; then
                    _hbf=$_hbn
                    [ "$BLOCK_UPDATES" = 1 ] && { _uc=0; upd_watch; }
                fi
                # The updater's check at start, if it shows up later
                [ "$BLOCK_UPDATES" = 1 ] && upd_leak_check
                if [ "$_hf" -ge "$HOSTS_FIX_MIN" ] && [ -n "$(hosts_kept_missing)" ]; then
                    _hf=0
                    _uc=0
                    [ "$BLOCK_UPDATES" = 1 ] && upd_watch
                    [ "$BLOCK_RS" = 1 ] && rs_watch
                fi
            fi
        fi
        # The app removed: undo everything (a folder check every APP_CHECK_EVERY)
        if [ -n "$_appd" ]; then
            _ac=$((_ac + WATCH_EVERY))
            if [ "$_ac" -ge "$APP_CHECK_EVERY" ]; then _ac=0; app_removed "$_appd" && app_removed_cleanup; fi
        fi
        # The download guard: a file check, and the updater asked only when busy
        if [ "$BLOCK_UPDATES" = 1 ] && [ "$STOP_DL" = 1 ]; then
            _gq=$((_gq + WATCH_EVERY))
            if [ "$_gq" -ge "$GUARD_EVERY" ]; then _gq=0; dl_guard; fi
        fi
        # --ipv6-off: webOS can turn IPv6 on again when it reconnects.  One
        # read, no subprocess.
        if [ "$IPV6_OFF" = 1 ]; then
            _v6=""
            { read -r _v6 < "$IPV6_CONF/eth0/disable_ipv6"; } 2>/dev/null
            [ "$_v6" = 0 ] && ipv6_off
        fi
        # A hung adapter: the cable link is up and the TV keeps sending, but
        # nothing comes back (DonZoomik saw Realtek adapters do this on LG's
        # USB controller).  Three sysfs reads, no subprocess.
        if [ "$WATCH" = 1 ]; then
            _hc="" _rx="" _tx=""
            { read -r _hc < "$NET/eth0/carrier"; read -r _rx < "$NET/eth0/statistics/rx_packets"; read -r _tx < "$NET/eth0/statistics/tx_packets"; } 2>/dev/null
            if [ "$_hc" = 1 ] && [ -n "$_rx" ] && [ "$_rx" = "$_prx" ] && [ -n "$_ptx" ] && [ "${_tx:-0}" -gt "$_ptx" ]; then
                _stall=$((_stall + WATCH_EVERY))
            else
                _stall=0
            fi
            _prx=$_rx _ptx=$_tx
            if [ "$_stall" -ge "$HANG_SECS" ] && { [ -z "$_last_reset" ] || [ $((_clock - _last_reset)) -ge "$HANG_EVERY" ]; } && is_usb_nic eth0; then
                _last_reset=$_clock _stall=0 _prx="" _ptx=""
                replug_hung
                continue
            fi
        fi
        # Wi-Fi fallback: the cable link is one sysfs read, no subprocess
        if [ "$WIFI_FALLBACK" = 1 ]; then
            _car=""
            { read -r _car < "$NET/eth0/carrier"; } 2>/dev/null
            if [ "$_car" = 1 ]; then
                _down=0
                _wifi_tried=""
                if [ -n "$_wifi_on" ]; then
                    _up=$((_up + WATCH_EVERY))
                    if [ "$_up" -ge "$WIFI_BACK_SECS" ]; then wifi_back; fi
                fi
            else
                _up=0
                _down=$((_down + WATCH_EVERY))
                if [ "$_down" -ge "$WIFI_GRACE" ] && [ -z "$_wifi_tried" ] && [ -z "$_wifi_on" ]; then wifi_fallback; fi
            fi
        fi
        # Cheap checks first, with no subprocesses: is anything bound to
        # cdc_ncm or cdc_ether, and did the list of network interfaces change? Only then
        # look closer. This keeps each check to well under a millisecond.
        _cdc=0
        for _f in "$USB_DRIVERS"/cdc_ncm/*:* "$USB_DRIVERS"/cdc_ether/*:*; do [ -e "$_f" ] && { _cdc=1; break; }; done
        _now=""
        for _p in "$NET"/*; do _now="$_now ${_p##*/}"; done
        _changed=0
        [ "$_now" != "$_last" ] && _changed=1
        _last=$_now
        if [ -n "$DRIVER" ] && [ "$_cdc" = 1 ] && takeover_pending; then
            echo "=== $(date) adapter is on a generic driver again ==="
            link_event generic
            takeover_after_standby
            continue
        fi
        [ "$WATCH" = 1 ] || continue
        # Plugging or unplugging adds or removes an interface. A swap that
        # failed is retried only when something changes.
        [ "$_changed" = 1 ] || continue
        _u=$(find_usb_nic)
        if [ -n "$_u" ] && [ "$_u" != eth0 ]; then
            # Don't retry a swap that already failed until something changes
            [ "$_u" = "$_skip" ] && continue
            echo "=== $(date) adapter $_u appeared ==="
            link_event plugged
            sleep "$SETTLE_SECS"
            take_over
            wait_for_nic
            swap_in || _skip=$(find_usb_nic)
        elif [ -z "$_u" ] && [ ! -e "$NET/eth0" ] && [ -n "$(find_builtin_nic)" ]; then
            echo "=== $(date) adapter gone ==="
            link_event unplugged
            swap_out
            _skip=""
        else
            _skip=""
        fi
    done
}

# eth0, the adapter, stopped receiving: unplug and plug it back in software
# (as after standby), then make it eth0 again.  The watch loop moves it back
# to the faster driver, if one is set up.
replug_hung() {
    _hl=$(readlink "$NET/eth0/device" 2>/dev/null)
    _hdev=${_hl##*/}
    _hdev=${_hdev%%:*}
    [ -n "$_hdev" ] && [ -e "$USB_DEVS/$_hdev" ] || return 0
    echo "=== $(date) eth0 sent for ${HANG_SECS}s with nothing coming back, cable link up: the adapter seems hung.  Re-plugging it in software. ==="
    link_event hung
    sys_write "$USB_DEVS/$_hdev/authorized" 0
    sleep 2
    sys_write "$USB_DEVS/$_hdev/authorized" 1
    wait_for_nic
    _hu=$(find_usb_nic)
    [ -n "$_hu" ] && [ "$_hu" != eth0 ] && swap_in
    toast hung
    return 0
}

# What the boot hook does: wait for the adapter, then swap. The hook runs
# this in the background, so it never holds up the Homebrew Channel startup,
# and it changes nothing when no adapter shows up.
# toast_text WHICH: a message for the TV screen, in the app's language
toast_text() {
    case "$UI_LANG:$1" in
        ru:dl-stopped) echo "остановлена загрузка обновления прошивки." ;;
        es:dl-stopped) echo "se detuvo la descarga de una actualización de firmware." ;;
        *:dl-stopped) echo "stopped a firmware update download." ;;
        ru:hung) echo "USB-адаптер перестал отвечать, поэтому он был перезапущен." ;;
        ru:old-kernel) echo "быстрый драйвер собран для старого ядра, поэтому после обновления прошивки он не загружен.  Откройте приложение, чтобы выбрать подходящий." ;;
        ru:not-loaded) echo "быстрый драйвер не загружен.  Подробности в приложении." ;;
        ru:no-swap) echo "USB-адаптер не удалось сделать проводным портом, поэтому телевизор работает через свой порт или Wi-Fi.  Подробности в приложении." ;;
        es:hung) echo "el adaptador USB dejó de responder, así que se reinició." ;;
        es:old-kernel) echo "el controlador más rápido estaba hecho para el kernel anterior, así que no se cargó tras la actualización de firmware.  Abra la aplicación para elegir uno que sirva." ;;
        es:not-loaded) echo "el controlador más rápido no se cargó.  Abra la aplicación para ver los detalles." ;;
        es:no-swap) echo "no se pudo hacer del adaptador USB el puerto cableado, así que el televisor usa su propio puerto o el Wi-Fi.  Abra la aplicación para ver los detalles." ;;
        *:hung) echo "the USB adapter stopped answering, so it was restarted." ;;
        *:old-kernel) echo "the faster driver was built for the old kernel, so it wasn't loaded after the firmware update.  Open the app for one that fits." ;;
        *:not-loaded) echo "the faster driver wasn't loaded.  Open the app for details." ;;
        *:no-swap) echo "the USB adapter couldn't be made the wired port, so the TV is on its own port or Wi-Fi.  Open the app for details." ;;
    esac
}

# toast WHICH: a short message on the TV screen, for problems at boot that
# would otherwise only be in the log.  Best effort: nothing if webOS's
# notification service isn't there or refuses it.
toast() {
    command -v luna-send >/dev/null 2>&1 || return 0
    _tm=$(toast_text "$1" | tr -d '"\\')
    _tp="{\"sourceId\":\"org.ohmybahgosh.lgusb2eth0\",\"message\":\"LG-USB-2-ETH0: $_tm\"}"
    if command -v timeout >/dev/null 2>&1; then
        timeout 5 luna-send -n 1 luna://com.webos.notification/createToast "$_tp" > /dev/null 2>&1
    else
        luna-send -n 1 luna://com.webos.notification/createToast "$_tp" > /dev/null 2>&1
    fi
    echo "(shown on the TV) $_tm"
    return 0
}

# When the adapter comes up as eth0, webOS's Settings app pops its own "Wired
# Connection" toast, on every quick-start boot.  With --hide-wired-toast on,
# close it as soon as it shows.  That toast's sourceId is com.palm.app.settings
# (our own toasts use org.ohmybahgosh.lgusb2eth0, so this never closes ours),
# and closeToast {sourceId} removes a shown toast from that source.  We poll
# for a short window because the toast fires a moment after the link comes up;
# the caller runs this in the background so it never holds up boot.  Best
# effort: nothing happens if webOS's notification service isn't there.
WIRED_TOAST_SRC="com.palm.app.settings"
hide_wired_toast() {
    command -v luna-send >/dev/null 2>&1 || return 0
    _hwt_p="{\"sourceId\":\"$WIRED_TOAST_SRC\"}"
    _hwt_n=0
    while [ "$_hwt_n" -lt "${HIDE_TOAST_SECS:-12}" ]; do
        limited luna-send -n 1 luna://com.webos.notification/closeToast "$_hwt_p" > /dev/null 2>&1
        sleep 1
        _hwt_n=$((_hwt_n + 1))
    done
    return 0
}

boot_run() {
    echo "=== $(date) boot hook (wait ${WAIT_SECS}s${PIN_MAC:+, MAC $PIN_MAC}${MODULE:+, module $MODULE}) ==="
    [ "$BLOCK_UPDATES" = 1 ] && updates_block boot
    [ "$BLOCK_UPDATES" = 1 ] && upd_leak_check
    [ "$BLOCK_RS" = 1 ] && rs_block
    [ "$IPV6_OFF" = 1 ] && ipv6_off
    # Not $(load_module): that would run it in a subshell
    _lmf=${RUN_DIR:-/tmp}/lg-usb-2-eth0.boot
    load_module > "$_lmf" 2>&1
    _lm=$(cat "$_lmf" 2>/dev/null)
    rm -f "$_lmf"
    [ -n "$_lm" ] && echo "$_lm"
    case "$_lm" in
        *"a firmware update?"*) toast old-kernel ;;
        "Not loading"*) toast not-loaded ;;
    esac
    _t=0
    while [ "$_t" -lt "$WAIT_SECS" ] && [ -z "$(find_usb_nic)" ]; do
        sleep 2
        _t=$((_t + 2))
    done
    if [ -n "$(find_usb_nic)" ]; then
        # Give a freshly attached adapter a moment to settle
        sleep "$SETTLE_SECS"
        take_over
        wait_for_nic
        swap_in
        _swr=$?
        [ "$_swr" = 1 ] && toast no-swap
        # eth0 just came up: webOS pops its own "Wired Connection" toast.
        # Close it in the background if asked, so it never holds up boot.
        [ "$_swr" != 1 ] && [ "$HIDE_WIRED_TOAST" = 1 ] && ( hide_wired_toast ) &
    else
        echo "No USB Ethernet adapter after ${WAIT_SECS}s. Leaving the built-in port as eth0."
    fi
    # Off for standby when the TV lost power: connect it again
    [ -f "$WAKE_MARK" ] && wake_restore
    if [ "$WIFI_WAKE" = 1 ]; then
        stop_wake
        ( wake_watch ) &
        echo $! > "$WAKE_PID_FILE"
    fi
    [ "$IPV6_OFF" = 1 ] && ipv6_off
    [ "$EEE_OFF" = 1 ] && eee_off
    if [ "$WATCH" = 1 ] || [ -n "$DRIVER" ] || [ "$WIFI_FALLBACK" = 1 ] || [ "$IPV6_OFF" = 1 ] || [ "$BLOCK_UPDATES" = 1 ] || [ "$BLOCK_RS" = 1 ] || [ "$EEE_OFF" = 1 ]; then watch_run; fi
    return 0
}
CORE_EOF
)
eval "$CORE"

# === TV details ===
# Value of "key": "value" in a small JSON file or text (no jq on the TV)
json_get() {
    sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "${2:--}" 2>/dev/null | head -n 1
}

# Run a command with a time limit when busybox timeout is there
limited() {
    if command -v timeout >/dev/null 2>&1; then timeout 5 "$@"; else "$@"; fi
}

# app_value VALUE: VALUE if it's a plain name or version, otherwise nothing
app_value() { case "$1" in ''|*[!A-Za-z0-9._-]*) ;; *) echo "$1" ;; esac; }

# Fills TV_MODEL, WEBOS_RELEASE, WEBOS_NAME, FIRMWARE
tv_info() {
    [ -n "$TV_INFO_DONE" ] && return 0
    TV_INFO_DONE=1
    WEBOS_RELEASE=$(json_get webos_release "$OS_INFO")
    FIRMWARE=$(json_get webos_manufacturing_version "$OS_INFO")
    [ -n "$WEBOS_RELEASE" ] || WEBOS_RELEASE=$(limited nyx-cmd OSInfo query webos_release 2>/dev/null)
    [ -n "$WEBOS_RELEASE" ] || WEBOS_RELEASE=$(sed -n 's/^VERSION_ID=//p' "${LGU2E_ROOT}/etc/os-release" 2>/dev/null | tr -d '"')
    TV_MODEL=""
    if command -v luna-send >/dev/null 2>&1; then
        INFO=$(limited luna-send -n 1 -f luna://com.webos.service.tv.systemproperty/getSystemInfo \
            '{"keys":["modelName","firmwareVersion"]}' 2>/dev/null)
        TV_MODEL=$(echo "$INFO" | json_get modelName)
        [ -n "$FIRMWARE" ] || FIRMWARE=$(echo "$INFO" | json_get firmwareVersion)
    fi
    # The app asks the TV itself and passes these on, for when the commands
    # above come back empty under the Homebrew Channel
    [ -n "$FIRMWARE" ] || FIRMWARE=$(app_value "${LGU2E_APP_FIRMWARE:-}")
    [ -n "$TV_MODEL" ] || TV_MODEL=$(app_value "${LGU2E_APP_MODEL:-}")
    # LG's marketing names: 7.x is webOS 22, 8.x webOS 23, 9.x webOS 24, 10.x webOS 25,
    # 11.x webOS 26
    case "$WEBOS_RELEASE" in
        [1-6].*) WEBOS_NAME="webOS ${WEBOS_RELEASE%%.*}" ;;
        [7-9].*|1[0-9].*) WEBOS_NAME="webOS $((${WEBOS_RELEASE%%.*} + 15))" ;;
        *) WEBOS_NAME="webOS" ;;
    esac
}

print_tv() {
    tv_info
    echo "Model:     ${TV_MODEL:-unknown}"
    echo "webOS:     $WEBOS_NAME (${WEBOS_RELEASE:-unknown}), firmware ${FIRMWARE:-unknown}"
    echo "Kernel:    $(uname -m), $(uname -r)"
}

hbc_present() { [ -d "${LGU2E_ROOT}/var/lib/webosbrew" ] || [ -d "$HBC_DIR" ]; }

# Everything this script needs before it changes anything
preflight() {
    [ -n "$LGU2E_ROOT" ] || [ "$(id -u)" = 0 ] || error_exit "Run this as root on the TV (it needs a rooted TV)."
    [ -r "$OS_INFO" ] || command -v luna-send >/dev/null 2>&1 || \
        warn "This does not look like webOS. Carrying on, but check you're on the TV."
    command -v ip >/dev/null 2>&1 || error_exit "The 'ip' command is missing, so interfaces can't be renamed."
    ip link show >/dev/null 2>&1 || error_exit "'ip link' does not work here."
    [ -d "$NET" ] || error_exit "$NET is missing, so network devices can't be checked."
}

# === Driver modules ===
# The name a .ko file registers as, read from its modinfo (no modinfo on TVs)
module_name() {
    tr -c '[:alnum:]_=.-' '\n' < "$1" 2>/dev/null | sed -n 's/^name=//p' | head -n 1
}

# Fill DRIVER from MODULE, and check both
resolve_driver() {
    [ -n "$MODULE" ] || return 0
    sig_enforced && error_exit "$SIG_MSG"
    if [ ! -r "$MODULE" ]; then
        # A mistyped folder (issue #22), or a driver not downloaded yet
        if [ -r "$DRIVER_DIR/${MODULE##*/}" ]; then
            error_exit "Module file $MODULE does not exist.  Did you mean $DRIVER_DIR/${MODULE##*/}?"
        elif pick_driver "$(uname -r)" >/dev/null 2>&1; then
            error_exit "Module file $MODULE does not exist.  Run 'sh $0 get-driver' first: it downloads the driver for this TV to $DRIVER_DIR and prints the install command.  In the TV app, Faster driver does both."
        fi
        error_exit "Module file $MODULE does not exist."
    fi
    if [ -z "$DRIVER" ]; then
        DRIVER=$(module_name "$MODULE")
        [ -n "$DRIVER" ] || { DRIVER=${MODULE##*/}; DRIVER=${DRIVER%.ko}; }
    fi
    case "$DRIVER" in ''|*[!A-Za-z0-9_]*) error_exit "Could not work out the driver name of $MODULE." ;; esac
    _vm=$(module_kernel "$MODULE")
    if ! module_fits "$MODULE"; then
        error_exit "$MODULE is built for kernel $_vm, but this TV runs $(uname -r). Loading it could crash the TV."
    fi
    MODULE_SHA=""
    command -v sha256sum >/dev/null 2>&1 && MODULE_SHA=$(sha256sum "$MODULE" | awk '{print $1}')
    return 0
}

# For apply: use the installed hook's module unless one was given
use_hook_driver() {
    _saved_sha=""
    if [ "$SET_MODULE" = 0 ] && [ "$(hook_state)" = enabled ]; then
        MODULE=$(hook_setting MODULE)
        DRIVER=$(hook_setting DRIVER)
        _saved_sha=$(hook_setting MODULE_SHA)
    fi
    if [ "$SET_MAC" = 0 ] && [ "$(hook_state)" = enabled ]; then PIN_MAC=$(hook_setting PIN_MAC); fi
    if [ "$SET_RTK" = 0 ]; then _v=$(hook_setting REALTEK_MODE); [ -n "$_v" ] && REALTEK_MODE=$_v; fi
    [ -n "$MODULE" ] || return 0
    resolve_driver
    # Check against the checksum saved at install, not the file as it is now
    [ -n "$_saved_sha" ] && MODULE_SHA=$_saved_sha
    return 0
}

# pick_driver KERNEL: of the known drivers for KERNEL, the one that supports
# the adapter plugged in now, or else the first
pick_driver() {
    _pl=$(known_driver "$1") || return 1
    _pf="" _pk=""
    while IFS= read -r _pline; do
        [ -n "$_pline" ] || continue
        [ -n "$_pf" ] || _pf=$_pline
        # shellcheck disable=SC2086 # split the fields on purpose
        set -- $_pline
        if supported_adapter "$5" >/dev/null; then _pk=$_pline; break; fi
    done <<EOF
$_pl
EOF
    echo "${_pk:-$_pf}"
}

# adapter_id NAME: the vid:pid of a USB network interface
adapter_id() { echo "$(sysval "$NET/$1/device/../idVendor"):$(sysval "$NET/$1/device/../idProduct")"; }

# supported_adapter IDS: the vid:pid of a plugged-in adapter that's in the
# comma-separated IDS, whether or not the kernel gave it a driver yet (on
# TVs where LG removed the Realtek driver, it may have none at all)
supported_adapter() {
    _sa=$(find_usb_nic)
    if [ -n "$_sa" ]; then
        _sid=$(adapter_id "$_sa")
        case ",$1," in *",$_sid,"*) echo "$_sid"; return 0 ;; esac
    fi
    for _u in "$USB_DEVS"/*; do
        [ -r "$_u/idVendor" ] || continue
        _sid="$(sysval "$_u/idVendor"):$(sysval "$_u/idProduct")"
        case ",$1," in *",$_sid,"*) echo "$_sid"; return 0 ;; esac
    done
    return 1
}

# private_dir DIR: DIR as a folder only this user can write.  Anything else
# there (a file, a link, or a folder someone else made or can write to) is
# moved aside first, so nothing in it can be swapped between a check and its
# use.  Readable by all, since webOS 26's installer reads the update from it.
private_dir() {
    if [ -L "$1" ] || { [ -e "$1" ] && [ ! -d "$1" ]; }; then
        mv -f "$1" "$1.bad.$$" 2>/dev/null || rm -f "$1" 2>/dev/null || return 1
    fi
    if [ -d "$1" ]; then
        # (an ls that can't tell leaves it be, rather than moving it every run;
        # busybox has no stat or find everywhere, and the name is fixed)
        # shellcheck disable=SC2012
        case "$(ls -ldn "$1" 2>/dev/null | awk '{print $1, $3}')" in
            ''|d????-??-?*" $(id -u)") ;;
            *) mv -f "$1" "$1.bad.$$" 2>/dev/null || return 1 ;;
        esac
    fi
    [ -d "$1" ] || mkdir -p "$1" 2>/dev/null || return 1
    chmod 755 "$1" 2>/dev/null
}

# Download over HTTPS only. TLS protects the download, but the pinned SHA-256
# is what decides whether the file is kept, so a proxy, an old certificate
# store or busybox wget (which may not check certificates) can't slip a
# different file through. They can only make the download fail.
fetch() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --proto '=https' --connect-timeout 20 --max-time 300 --retry 2 -o "$1" "$2"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -T 30 -O "$1" "$2"
    else
        echo "Neither curl nor wget is available."
        return 1
    fi
}

# Certificates can't be checked with a clock that's years off, which happens
# right after boot before the TV syncs its time
clock_ok() {
    _y=$(date +%Y 2>/dev/null)
    case "$_y" in ''|*[!0-9]*) return 0 ;; esac
    [ "$_y" -ge 2025 ]
}

download_help() {
    echo "If the download keeps failing:"
    echo "  - Check the TV is online and its clock is right (it says: $(date))."
    echo "  - Older firmware can have an out-of-date certificate store. Download the file on"
    echo "    your computer instead, copy it to the TV (for example with scp), then run:"
    echo "      sh $0 get-driver --file /path/to/$1"
    echo "    The file is checked against the same SHA-256 either way."
}

get_driver() {
    preflight
    _k=$(uname -r)
    if sig_enforced; then info "$SIG_MSG"; return 0; fi
    _kd=$(pick_driver "$_k") || {
        info "No known better driver for kernel $_k."
        echo "If someone has built one for this exact kernel, install it with --module /full/path/driver.ko."
        return 0
    }
    # shellcheck disable=SC2086 # split the fields on purpose
    set -- $_kd
    _url=$1 _sum=$2 _file=$3 _page=$4 _ids=$5 _mirror=${6:-}
    _dest="$DRIVER_DIR/$_file"
    info "Kernel $_k has a known better driver: $_file"
    echo "  Built and published by: $_page"
    echo "  Download: $_url"
    [ -n "$_mirror" ] && echo "  Mirror, if that fails: $_mirror"
    echo "  It's a kernel module from that project, not from LG-USB-2-ETH0. It's only offered"
    echo "  for this exact kernel, and its SHA-256 is checked before it's kept."
    if _gid=$(supported_adapter "$_ids"); then
        echo "  It supports your adapter ($_gid)."
    elif [ -n "$(find_usb_nic)" ]; then
        warn "It doesn't support your adapter ($(adapter_id "$(find_usb_nic)")), so it wouldn't help with this one."
    fi
    command -v sha256sum >/dev/null 2>&1 || error_exit "sha256sum is missing, so the download can't be checked. Nothing changed."
    if [ -f "$_dest" ] && [ "$(sha256sum "$_dest" | awk '{print $1}')" = "$_sum" ]; then
        success "Already downloaded and verified: $_dest"
    else
        mkdir -p "$DRIVER_DIR" || error_exit "Could not create $DRIVER_DIR."
        if [ -n "$DRIVER_FILE" ]; then
            [ -r "$DRIVER_FILE" ] || error_exit "Can't read $DRIVER_FILE."
            cp -f "$DRIVER_FILE" "$_dest.part" || error_exit "Could not copy $DRIVER_FILE."
        else
            confirm "Download it?" || { echo "Cancelled. Nothing changed."; return 1; }
            clock_ok || warn "The TV's clock says $(date). Certificates can't be checked until it's right, so the download may fail."
            # The author's copy first, then the mirror if that download fails
            # or isn't the right file.  The checksum below decides either way.
            _gotit=0
            for _u in "$_url" $_mirror; do
                [ "$_u" = "$_url" ] || echo "  Trying the mirror: $_u"
                if fetch "$_dest.part" "$_u" && [ "$(sha256sum "$_dest.part" | awk '{print $1}')" = "$_sum" ]; then
                    _gotit=1; break
                fi
            done
            if [ "$_gotit" = 0 ] && [ ! -s "$_dest.part" ]; then
                rm -f "$_dest.part"
                download_help "$_file"
                error_exit "Download failed. Nothing changed."
            fi
        fi
        _got=$(sha256sum "$_dest.part" | awk '{print $1}')
        if [ "$_got" != "$_sum" ]; then
            rm -f "$_dest.part"
            error_exit "Checksum mismatch (got $_got, expected $_sum). The file was deleted and nothing changed."
        fi
        _vm=$(module_kernel "$_dest.part")
        if ! module_fits "$_dest.part"; then
            rm -f "$_dest.part"
            error_exit "The module is built for kernel $_vm, not $_k. The file was deleted and nothing changed."
        fi
        mv -f "$_dest.part" "$_dest" || error_exit "Could not save $_dest."
        success "Verified and saved: $_dest"
        if uses_usbnet "$_dest" && ! fetch_usbnet "$DRIVER_DIR"; then
            error_exit "This kernel has no usbnet, which the driver needs, and its usbnet.ko couldn't be downloaded and verified."
        fi
    fi
    echo "Install it with:"
    echo "  sh $0 install --module $_dest"
}

# driver_for_now: the known driver for the kernel running now that supports
# the adapter plugged in now, as pick_driver prints it
driver_for_now() {
    _dfn=$(pick_driver "$(uname -r)") || return 1
    supported_adapter "$(echo "$_dfn" | awk '{print $5}')" >/dev/null || return 1
    echo "$_dfn"
}

# Where the faster-driver option stands, so it's only offered when it fits:
#   active       a --module driver is set up and passes its checks
#   replace      set up, but built for another kernel (after a firmware
#                update), and a driver is known for the new kernel and the
#                adapter plugged in now
#   wrong-kernel set up, but built for another kernel, and nothing known yet
#   changed      set up, but the file changed since install
#   missing      set up, but the file is gone
#   available    not set up; a driver is known for this exact kernel and the
#                adapter plugged in now is one it can run
#   none         nothing to offer: no known driver for this kernel, or no
#                adapter, or an adapter the driver isn't for
driver_offer() {
    _om=$(hook_setting MODULE)
    if [ -n "$_om" ]; then
        [ -r "$_om" ] || { echo missing; return; }
        if ! module_fits "$_om"; then
            if driver_for_now >/dev/null; then echo replace; else echo wrong-kernel; fi
            return
        fi
        _os=$(hook_setting MODULE_SHA)
        if [ -n "$_os" ] && command -v sha256sum >/dev/null 2>&1 && [ "$(sha256sum "$_om" | awk '{print $1}')" != "$_os" ]; then
            echo changed; return
        fi
        # A rebuild of the driver set up here is known (like the ASIX builds
        # with Linux's 2022 RX fix): offer it, if the one set up is one it
        # replaced, rather than a module of the user's own
        if [ -n "$_os" ] && case " $SUPERSEDED_DRIVERS " in *" $_os "*) true ;; *) false ;; esac && _nd=$(driver_for_now); then
            # shellcheck disable=SC2086 # split the fields on purpose
            set -- $_nd
            if [ "$3" = "${_om##*/}" ] && [ "$2" != "$_os" ]; then echo newer; return; fi
        fi
        echo active; return
    fi
    sig_enforced && { echo none; return; }
    _okd=$(pick_driver "$(uname -r)") || { echo none; return; }
    # Only when the module supports a plugged-in adapter
    # shellcheck disable=SC2086 # split the fields on purpose
    set -- $_okd
    if supported_adapter "$5" >/dev/null; then echo available; else echo none; fi
}

# === Testing new drivers ===
# The adapters each kind of experimental driver supports (from their
# aliases): Realtek's r8152 v2.22.1 as DonZoomik patched it (r8152_oot, the
# same as his), and the kernel's own r8152 and ax88179_178a of 4.4 kernels
R8152_IDS="045e:07ab,045e:07c6,04e8:a101,0955:09ff,0bda:8050,0bda:8152,0bda:8153,13b1:0041,17ef:304f,17ef:3062,17ef:3069,17ef:7205,17ef:720c,17ef:7214,2357:0601"
R8152_54_IDS="045e:07ab,045e:07c6,045e:0927,04e8:a101,0955:09ff,0bda:8050,0bda:8152,0bda:8153,13b1:0041,17ef:304f,17ef:3062,17ef:3069,17ef:7205,17ef:720c,17ef:7214,17ef:721e,17ef:a387,2357:0601"
AX88179_IDS="04e8:a100,0b95:178a,0b95:1790,0df6:0072,17ef:304b,2001:4a00"
# The kernel's own aqc111, dm9601 and lan78xx, built for kernels that leave
# them out.  Older kernels' copies know fewer adapters.
AQC111_IDS="0b95:2790,0b95:2791,1c04:0015,20f4:e05a,2eca:c101"
DM9601_IDS="0586:3427,07aa:9601,0a46:0268,0a46:0269,0a46:1269,0a46:6688,0a46:8515,0a46:9000,0a46:9601,0a46:9620,0a46:9621,0a46:9622,0a47:9601,0fe6:8101,0fe6:9700"
DM9601_44_IDS="07aa:9601,0a46:0268,0a46:0269,0a46:1269,0a46:6688,0a46:8515,0a46:9000,0a46:9601,0a46:9620,0a46:9621,0a46:9622,0a47:9601,0fe6:8101,0fe6:9700"
LAN78XX_IDS="0424:7800,0424:7801,0424:7850,07c9:0012"
LAN78XX_596_IDS="0424:7800,0424:7801,0424:7850"
LAN78XX_44_IDS="0424:7800,0424:7850"
R8152_OOT_IDS="045e:07ab,045e:07c6,045e:0927,045e:0c5e,04e8:a101,0955:09ff,0b05:1976,0b05:1d91,0bda:8050,0bda:8053,0bda:8152,0bda:8153,0bda:8155,0bda:8156,0bda:8157,0bda:815a,13b1:0041,17ef:304f,17ef:3052,17ef:3054,17ef:3057,17ef:3062,17ef:3069,17ef:3082,17ef:3098,17ef:7205,17ef:720a,17ef:720b,17ef:720c,17ef:7214,17ef:721e,17ef:8153,17ef:a359,17ef:a387,2357:0601,2baf:0012"

# The untested drivers, one per line: kernel, chip ("-" for any), file and
# SHA-256.  A chip-specific one is in <kernel>-<chip> in the mirror's
# experimental folder, others in <kernel>.  One kernel name can run on
# several chips with different configs, so most are built per chip.
# Drivers built here that a tester has reported working, in the same
# "kernel chip file sha256" form as EXPERIMENTAL_DRIVERS below and from the
# same mirror commit.  get-driver offers them like any other known driver.
# scripts/drivers.py promote moves a row here from a driver test report.
TESTED_DRIVERS="4.4.84-612.jcl4tv.40 k6lp r8152.ko 90bb0e88c56b405e730af673c9309a215eaea6ce4ce888fbd3c71285f9e47717
5.4.268-320 - r8152_oot.ko 952bb6b87b7889d4f6d197133d86ed16630d79c1c56c2f96ad89a51f4c4028f0
4.4.3-119.drd4tv.6 m16p r8152_oot.ko af80711e8fea081b836281223660b721dd26ba995f5f5e312e133885f7ad2c84
4.4.3-119.drd4tv.6 m16p ax88179_178a.ko f302954a141505e065aa98fe23bd8681ab0487cf7841029eec2b6432a40af47f
4.4.3-119.drd4tv.6 m16p usbnet.ko 83a046f10e739ebde0782973afd24146ba3b5d1052af9c5040bf481446db2d0c
4.4.84-150.glacier.2 - ax88179_178a.ko b2f87b23cb3c823a47fe668b010cb033d6bb69edc38f7c1f819c6914bb38828c
4.4.84-150.glacier.2 - usbnet.ko 0b0e23b0484ba216755d95789f2e5836675972d6aadf6d3f246cfb430f3741b2
5.4.96-115.22.meru.2 k8lp r8152_oot.ko 7ca7a20d8fa214e1fba824e18f75d28a67192a43d3f00813c52b44700fc27c99
5.4.268-223.29.okapi.pine.4 k8hpp ax88179_178a.ko 4660988c93c322b7c2b568b5bc099fd302b97b43d44a5ea613f17c27f52988de
4.4.84-636.glacier.26 lm18a r8152_oot.ko 99c81dd48fb3feb3cc0d289a28e3d606dc8631106fcc00c3fb141117d3507321
4.4.84-723.kcl4tv.20 k7lp r8152_oot.ko ec89ac2a0da869e2a784bca7c9304dc69a229f9cd8ff3f5673db82ee943e0015
4.4.84-229.kcl4tv.6 o20n r8152_oot.ko 6cd57779ce7c17522553a69bbb3a2758aa8f68237d4629e01243040aeae79fff
5.4.268-294.24.papikonda.2 k24 r8152_oot.ko cd06aaa0cd54da1de85e1e70568f2521aa539e3fc7695e85361c4524cb758da6
5.4.268-329.ptl4tv.2 - r8152_oot.ko 450d1655b507c61a50cc94640926c727bd528bfb4bbd0e2b277f7e50c0ad81a9
4.4.84-899.19.koli.1 - ax88179_178a.ko fcd00e5b0607a2ec736287b1c1e4bce90075447faa4e39326fbc762e422d93a6
4.4.84-899.19.koli.1 - usbnet.ko 9674ec86e7e586bcd7dcd911c94d99afbc92293a954009e2cfcaa31e2e265817
4.4.84-899.19.koli.1 - r8152_oot.ko e863bc0c1ae38da9598788f374346e92c1bdea40d725656ebd5e2c12def78f3d
4.4.84-612.40.jimna.1 k6hp ax88179_178a.ko 418019e754885532917ace18a17f7dd9e8cc014e847b19f0e4df0c75b8f2652e
5.4.268-223.29.okapi.5 k8lpn2 ax88179_178a.ko b4d24657eeed098a9a0fc64ea3b3826a29763cc1079fc2aef0886c176e74bde3
4.4.84-150.glacier.2 - r8152_oot.ko e50889d81f41dfc4c8a3c36c4d22a27068d1c859aa560ea354ccf50fe6110997
4.4.84-899.kcl4tv.22 - r8152_oot.ko 8f501b4f463d8dce2a6e99fc8d825062361e9924fde41ca544d4621b76fb2f56
6.12.44-352 o22n2 r8152_oot.ko ba1508b2cbd278220d5dcbe56bfd2bcfb1abfd645579c0c6be4e919d25998460
6.12.44-67.18.qilian.6 k24n r8152_oot.ko e2bc2bfed2a10e56a4306dae46e70401d35e9ae461b993c831c8083fd63d3491
6.12.44-67.18.qilian.6 k8lpn2 ax88179_178a.ko 1b292a997752680a134bf4f192175b558e8e5cac5d20e9f180bf06ff9a654e97
5.4.96-115.28.1.27.mirima.2 k8hp ax88179_178a.ko 4e59b942047b3b899764fcb1c40084177cc143dab629fc63d1a7a7db8056f260
5.4.96-115.28.1.27.mirima.2 k8hp r8152_oot.ko 0305a62fe89c64eda2e28c056c76cd16f8254003ae50836b7fd3f13eaaf50fb5
5.4.268-223.29.okapi.5 k24 ax88179_178a.ko e967c6fd76393e905e27f1c93e26f6f132f65a78a556283e1a32fce2f5508001
4.4.84-612.40.jimna.1 k6lp r8152_oot.ko c9cba7d0ad937c35ec6d32b9165575cc55522e44a5cef129222ff1c4f9ef03a2
4.4.84-612.40.jimna.1 k6lp ax88179_178a.ko 9958af77d87cf20226faaaea62a978c5166cdd8ed49348d09746bee3ab4a9ad3"

EXPERIMENTAL_DRIVERS="5.4.96-307 - r8152_oot.ko 8cbc4e1472de11d3720c36180e717a6dd95ca5d7875fb813febde6af44d927da
4.4.84-612.40.jimna.1 k6lp r8152.ko 388d01ae3d8d58ca7eb82e161bd5675e9d9f2be490a02c2f5c86c42be94edd8e
4.4.84-612.21.6.jardine.2 k6lp r8152.ko f4c84da8cf2cf24ec50daede4ff82f36112d745e59a3d3eef65de9a5edbc7c87
4.4.84-612.21.6.jardine.2 k6lp ax88179_178a.ko 36dfa2e1b4af251da8a0fa8d928cbd0e39307b4cb81d0516c41eca55342f9634
5.4.268-294.24.papikonda.2 k24n r8152_oot.ko 9d9a23b5c2384c9ec93c78a750f1b33e8ca73120f2dca9d826d0b77f274baeda
5.4.268-294.24.papikonda.2 k25lp r8152_oot.ko 31921857e73f83d8958d0d8afb79d4ee8a555128edd294e233fb96997c3decae
5.4.268-294.24.papikonda.2 k8hp r8152_oot.ko 6b771e9b1abe20dabff4278a0ce290f788d8498a9b39a4d954fc43fcf5570730
5.4.268-294.24.papikonda.2 k8hpp r8152_oot.ko f5612354712de5306fffc85084366d6e5afa97fe05af44c54ae20f9c7c59cdb3
5.4.268-294.24.papikonda.2 k8lpn r8152_oot.ko a995b73fe10ed405824f1e6fd733e8a2df76917f6afad5db9ca39dd612ee232f
5.4.268-294.24.papikonda.2 k8lpn2 r8152_oot.ko c888183287baa0d19befe5a335fb76c5d7fe1bf079eba09905531e2b1672b391
5.4.268-294.ptl4tv.24 k24n r8152_oot.ko 113c7828fea0beb02a7d0d8566bb90491d5b5736537079c2d2b0895db676a3ab
5.4.268-294.ptl4tv.24 k25lp r8152_oot.ko 9b0035c3094381980cb9ffda2b665e310c22ada4ca056a345f2ebf31fdd02d53
5.4.268-294.ptl4tv.24 k25lp ax88179_178a.ko 8749e6ffb723cd4ec5af3b15ae940f2c283f94be55e190cab1900ed3a1eba33f
5.4.96-115.30.mole.2 k8hp r8152_oot.ko 398b239f2298d00b3dea134eebfa84cee2d79c122f33f68349d923516f1e017c
5.4.96-115.30.mole.2 k8hp ax88179_178a.ko 0477df8c1d0dd44bd4ceb7dd33bd172564bd58a52384bb59e88be7b97fca8f53
5.4.96-115.30.mole.2 k8lp r8152_oot.ko 2405c5aeded1b052c6ee8f53c7498ac73f38a315788d056cc3eef462577fb801
5.4.96-115.30.mole.2 k8lp ax88179_178a.ko 0b7c7469168bdcea34d4f078d1d4ca5524cc9db8e6a080208f13e0b561a8ac6c
5.4.96-115.30.mole.2 k8ap r8152_oot.ko 65281484986c73df3f95abe7d2fda7bf7f7e0880c388f32732b34167a8a92b94
5.4.96-115.30.mole.2 k8ap ax88179_178a.ko b41746000c832c0e74336ba1794a4463ea9536144bce9fe0d34b837cb7bb1748
5.4.96-115.28.mirima.1 k8hp r8152_oot.ko 24eeec6deafe5fb73071732fd1e6bed6de94c5e9a6a877335b830f668829a00d
5.4.96-115.28.mirima.1 k8hp ax88179_178a.ko 8831df4b11bd315d1f32b9b458fe63c1a64f5cf9e23bf20f8022c06dad0ac768
5.4.96-115.28.mirima.1 k8lp r8152_oot.ko 12614a7b59b47a74dc53822436059795ed351a247eba0fcb34587c419d3352db
5.4.96-115.28.mirima.1 k8lp ax88179_178a.ko 7e06b553c576b656f99b0890fd50e73864412a50cc54617e0449621eadf8f985
5.4.96-115.28.mirima.1 k8ap r8152_oot.ko d097f39b6cad9a093cba010931e99b4af419ac25d15b2d0e9208198534dd848e
5.4.96-115.28.mirima.1 k8ap ax88179_178a.ko 6142d66920668a7a5eca6a093251911d1dba70ec533fa5b8b3b14cb50727746d
5.4.268-223.29.okapi.5 k24 r8152_oot.ko 512583cb47eaa2aba21f11425a181753688941e4f1d91f8733172e07483a721c
5.4.268-223.29.okapi.5 k8lpn2 r8152_oot.ko 2c8d545fea7b2cf301c93a3070ac1356e63140499524a211217a8f0e7b89a8bf
5.4.268-223.29.okapi.pine.4 k8hp r8152_oot.ko 116435a955c4121980a020ae695cb6795affa1d72f634de8fc3549fe9f0509cd
5.4.268-223.29.okapi.pine.4 k8hp ax88179_178a.ko e90e9d900d9384822aee7a9f83c9f3d17a218e364ef1e7b7e706ad59d7d80336
5.4.268-223.29.okapi.pine.4 k8lpn r8152_oot.ko ddffd97ee9436742be876b232f36d53ce051c9c0b2342491a865336193474885
5.4.268-223.29.okapi.pine.4 k8lpn ax88179_178a.ko 11f8789f03121444c344c4c3fd2865162ffb8ff4f6dfcb3471a0fb3997ee4710
5.4.268-223.obr4tv.42 k8hpt r8152_oot.ko 70b6b3f00f1659f33d8cebea170e10d23f67847fbce8750832132f0e18ced407
5.4.268-223.obr4tv.42 k8hpt ax88179_178a.ko 828c7e1633d21d106c193887f1026274a909231469590bc6d55870988457fec7
5.4.268-223.29.okapi.pine.4 k8hpp r8152_oot.ko 1f60160b502a51f7fdbf1347dc975f7ca68bd5d580336b56a8a23b175205d244
5.4.268-223.42.okapi.nmrm.2 k24t r8152_oot.ko b4d92c085389e0da84ec8261bd12767c64dde2035ac6c12b7e1dc982224f1ba0
5.4.268-223.42.okapi.nmrm.2 k24t ax88179_178a.ko 9e03193a7d548d6a5dc46b9c897dee0a41fbcd34c6816d3224bdbb6216aef3a8
5.4.96-115.16.mebbin.1 k8lp r8152_oot.ko 2551ed3d73a2a96106ab6256f50059a9f3a00691803589434c13526e9b35294f
5.4.96-115.16.mebbin.1 k8lp ax88179_178a.ko 8a50c7c5639bfba01e25dbd1bb58af3573f118a516f76e1948938bff9c81ac8e
5.4.96-115.16.mebbin.2 k8lp r8152_oot.ko 6746efadc3b19dd2a970aa5be002e72136860c10c0ced0423b28e56686233de7
5.4.96-115.16.mebbin.2 k8lp ax88179_178a.ko 46657e10e4b64b371cd9c8d5b1fdeb8aa388467384e7db07a76641f92bac4a4d
5.4.96-115.22.meru.2 k8hpt r8152_oot.ko 85483420c645c546cef952101254911409a813aec1b7b3701b5b13a5da421ea9
5.4.96-115.22.meru.2 k8hpt ax88179_178a.ko 0058054a1f2e9d49714cd07243e2f313a09fd95ef3d9f9dcaff7d5f0048ea2f7
5.4.96-115.22.meru.2 k8lp ax88179_178a.ko aeac4fceca06cbfd781993600b0e12dd4bdedaacd2ffcb2a3a1576c8c5ba341e
5.4.96-115.28.1.22.mirima.2 k8ap r8152_oot.ko 01e46f3241637977fe2c7539199b81b224a006631d572059b9b38b52714876ee
5.4.96-115.28.1.22.mirima.2 k8ap ax88179_178a.ko 36a3009ae7b279aa3a89bdd261644d2576285f891886fe7c5415e8a4faacc1de
5.4.96-115.9.marine.1 k8lp r8152_oot.ko 127a548bb76d831c094375b6463d28d81f371a51155227119ebb7ee45d62a5ce
5.4.96-115.9.marine.1 k8lp ax88179_178a.ko 181e8977e76639d5766fc027bb03a3b8f52d64c9d74103de9fa93558002f6bb6
5.4.96-132.40.nameri.2 k8hpp r8152_oot.ko 154147119ccf6f431e93581c7f9f15b635fc62603b2cfd1f69a4dde53a836112
5.4.96-132.40.nameri.2 k8hpp ax88179_178a.ko 25592e37d6236629544070d7eb5d179926e90ad947e66b613e9537be1a78d1de
5.4.96-132.40.nameri.2 k8lpn r8152_oot.ko caa832f4e4baeab1ed1e28988d4b1229e3b292305145d292335869b493c3e158
5.4.96-132.40.nameri.2 k8lpn ax88179_178a.ko 249644ba2ee0e30042d26ef1d8aa599c5541ee4944d96c7429d9af23684338fa
5.4.96-132.40.nameri.pine.1 k8hp r8152_oot.ko 1025328c8e302b29d18e5c10f1e207bdb61a76267223057c67f647eb4653d82b
5.4.96-132.40.nameri.pine.1 k8hp ax88179_178a.ko 2cf0f41d504a1d12c7a866000ca9f2bf5432c1ebc9d142dc4be2c8d8fa0ca1c8
5.4.96-132.50.namtok.2 k8hpp r8152_oot.ko 142319ec9bf7d1d9ac9c2d296f2908b364eeb538d706e3e6b80a9a3ec4bcad0e
5.4.96-132.50.namtok.2 k8hpp ax88179_178a.ko b8366d000e9af9df13217e976d9cf6c48d634f93745ac5d7bf0bd6274ed9e9bd
5.4.96-132.50.namtok.2 k8lpn r8152_oot.ko 3d4eaddec0bfb8951d174db5c359d31ade8a04bc1f7be9007d38990f48858bd4
5.4.96-132.50.namtok.2 k8lpn ax88179_178a.ko 059e77b32f43757d77bdf569e0958532b1fcee248a63290b091faf98b90f05d9
5.4.96-223.29.1.okapi.2 k24 r8152_oot.ko 6b4a954a30f722540f52af1d5785bbc5092ee4d694f084a63c099b50ce142050
5.4.96-223.29.1.okapi.2 k24 ax88179_178a.ko 34e87763eea658ae2e6357e6e3e1bff6a2dacadb883dd2d4207ab2262ac176cb
5.4.96-223.9.oeta.2 k24 r8152_oot.ko aabcb5cd3da9222940916b0f85922937dc3c3a28e9ebe41c646e12a723bb802f
5.4.96-223.9.oeta.2 k24 ax88179_178a.ko f9998630fc1636a825a9cfb04a47be3eafbd586c13991372b208f3ca447ddb64
5.4.96-223.9.oeta.2 k8lpn2 r8152_oot.ko 332888813780ceb254dca62972185c69f6c55b94282e58876fc9c355d80ce472
5.4.96-223.9.oeta.2 k8lpn2 ax88179_178a.ko 9da1d3babeea0d57beb8a1c843753ed1116a8e3dbb22f1a5d3d360169ce5e4ab
5.4.96-223.obr4tv.29 k24 r8152_oot.ko 952c2545a8a688981d16ed9f7865721d9a92e30b1d7e8a90f198eb46a4983c89
5.4.96-223.obr4tv.29 k24 ax88179_178a.ko 54fe356be801498f10cc454a2a23d45ae0aaa2305defa716f3089e361c85b270
4.4.84-612.40.jimna.1 k6hp r8152.ko 2502594b536faf6f62a6a89ad618e7d30d43bdcfa9970499196e1bcfcf8b231e
4.4.84-612.21.6.jardine.2 k6hp r8152.ko dd36ef69cf25345c225452aa311b8133dccd502990ef0a58fc3851c4920d21d3
4.4.84-612.21.6.jardine.2 k6hp ax88179_178a.ko 6456e0ada72ca3c7816c1946f8411fd3a29d0ec20f8cb5aab5c128874a93ff07
4.4.84-611.japoon.14 k6lp r8152.ko bd7b248ceea3045f2b60074b5cb2a9906cd41ab9b5f4c6ccc2817e0e427a90f7
4.4.84-611.japoon.14 k6lp ax88179_178a.ko 7acd952bfcb4d50c03e043496bc9abb0e05b73745ca53bf04b89e32f56581e24
5.4.268-294.15.paparoa.3 k24n r8152_oot.ko 842d39bae1ec00ddea3dd07d0fefd79af64b5040da551c5a0c5bd3be86d0aa2d
5.4.268-294.15.paparoa.3 k24n ax88179_178a.ko 55ac17026fcf1f299b43fa6ec0db71c8113ddc9395601623c0660e8626bed33c
5.4.268-294.15.paparoa.4 k24n r8152_oot.ko e1b94bccd19f11801e5a68249da96fae0b0bb8d8615e77320235dd7b8e9ccba2
5.4.268-294.15.paparoa.4 k24n ax88179_178a.ko 526ca15c80cf144a00ddf9bc241509f1472dea248b297758bc79376589c06b4d
5.4.268-294.15.paparoa.4 k25lp r8152_oot.ko 097fd4e6765bd1847d6ba0ed730055d323a5685a856929d67106d5a6fb4501d5
5.4.268-294.15.paparoa.4 k25lp ax88179_178a.ko 0dd0c5bb1058b8d8a7ccd34dd362987b2a34714703813723ed1ebf831ef154d2
5.4.268-294.17.paparoa.pine.2 k24 r8152_oot.ko e5c0c13999390c28cfc6def5029dc5c1fa22bf770e91bda48efac70d8a3689d6
5.4.268-294.17.paparoa.pine.2 k24 ax88179_178a.ko 76e824e8dc78e6290d0959cef1faafe9cf786b082befb89ebf2f2be037d04cc0
5.4.268-294.17.paparoa.pine.2 k8hp r8152_oot.ko 17f217cefd9cb059e8def04ec855fe6856338761eedd13753357ef893615d899
5.4.268-294.17.paparoa.pine.2 k8hp ax88179_178a.ko 3df66f4b56189dcadbe2f4f1dfcce337c6c7540fcd58771c500e37d173d9c167
5.4.268-294.17.paparoa.pine.2 k8hpp r8152_oot.ko 4ffee4fcc9a436a4085973b16aa5f66fff5728bcdbf2183d43ba2f35920179a6
5.4.268-294.17.paparoa.pine.2 k8hpp ax88179_178a.ko a99822635443d0fe3cc19b6413c5e5ced5d1be02b6f50dac7553b81e7868f7b0
5.4.268-294.17.paparoa.pine.2 k8lpn r8152_oot.ko 5afb498b290f7f4eea032b9e855a43f6d4ba499463cc6deb8557170f79a827b8
5.4.268-294.17.paparoa.pine.2 k8lpn ax88179_178a.ko c18b05e030b4422c240a26099f73979d26763667a6f1a9624efaa5908b0bdc22
5.4.268-294.17.paparoa.pine.2 k8lpn2 r8152_oot.ko 85f6c51cc43cc590c19b877fac35b05150a1c31f0e98b1f2f1de81089f0371ae
5.4.268-294.17.paparoa.pine.2 k8lpn2 ax88179_178a.ko 76a4bc015a3aa252ef4efc510459d3f73c4cd59acc947a42f55e1d0e4e93f8e1
4.4.84-612.40.jimna.1 k6hp r8152_oot.ko 92543de3d18db3a39577ddd82118694e14a51eeed6f85e88e16b62192deb3eba
4.4.84-612.21.6.jardine.2 k6lp r8152_oot.ko 78b6123ade80de24ee125f30d87a92a5a7aff351537cb29ba3e5f7793295849e
4.4.84-612.21.6.jardine.2 k6hp r8152_oot.ko 0b05d12230216382f60458f9b4966b135071ae06de4b8f47802b7447274a2f3b
4.4.84-611.japoon.14 k6lp r8152_oot.ko 79441333217f2abaae3ff8d44eefef20e3638d0f6325172cf7077cfbacdac0fa
4.4.84-612.jcl4tv.40 k6lp r8152_oot.ko 8df6d54ced5d6486449310efe16dfa5e89ad28cbd6d1e479c442b15174d665d3
4.4.84-611.japoon.14 k6lp dm9601.ko 73cd12fb3a107af4daebe5f8bb294814fb378600131a8e148682a5325bbcfc2b
4.4.84-611.japoon.14 k6lp lan78xx.ko b8d4c68bd1a1ca0a6fe7a793f2a7f5192e01922aeb4dcc1ee20fea7c7a6d5054
4.4.84-612.21.6.jardine.2 k6hp dm9601.ko 2a6c578c841e8ee1507b38ee40a01ff7cf56b299cbb8eb5ea89b72f542a91a92
4.4.84-612.21.6.jardine.2 k6hp lan78xx.ko c9061bdcc193c2f36df163f66178cf7431be2ca33eddbd07cf16a8e67bddb0bd
4.4.84-612.21.6.jardine.2 k6lp dm9601.ko 26226562ad7ddee2b58b7ecf54327b54b7d3d30d127dbb642b0a0e90655ace0b
4.4.84-612.21.6.jardine.2 k6lp lan78xx.ko 338396de596c647ad0d6a581b4bae8c18686bf13c1c25395a8772f721caed3d5
4.4.84-612.40.jimna.1 k6hp dm9601.ko e9e415185140fba3128d0a9f696ffe26f8899c060f9befcd606828a5b57732c2
4.4.84-612.40.jimna.1 k6hp lan78xx.ko 5d730e46e795e2c15b8ef7ab5728eb6a98d129ad9f423c0596c1524af1376907
4.4.84-612.40.jimna.1 k6lp dm9601.ko 90aad1fb3559b1cd9e801c6d3e88bb0d140edfc82fcf9aca969f841c977f3fe8
4.4.84-612.40.jimna.1 k6lp lan78xx.ko 45458e28e33681ba83b4b2e310a7802f025142d3e96ef4ebb585f9ddd436d967
4.4.84-612.jcl4tv.40 k6lp dm9601.ko ac05a0fbce0e34836879125214d967dbf5b4cddd1c686e16dbdf6a7b369fb247
4.4.84-612.jcl4tv.40 k6lp lan78xx.ko 7b62bcea300537121ce8a6c8f12d547e27841eb80d81876eb45e9e43e105aef7
5.4.268-223.29.okapi.5 k24 aqc111.ko 2ba31f797bce60a9ea495491d0f56b82296ebce9074168d801302c99dce97b6a
5.4.268-223.29.okapi.5 k24 dm9601.ko 5adfbb427ac0917f5b3e92e07014a7c09a3247108d09a996c20fe809363e112d
5.4.268-223.29.okapi.5 k24 lan78xx.ko 1d4df8cbef10eeedca9751cd11d3b93e7d7d9cf3988a1d228ef17269b0184d78
5.4.268-223.29.okapi.5 k8lpn2 aqc111.ko d68915711bde448026de577b3bcf81951ca27ff95a7638c81c216622eb6eca9a
5.4.268-223.29.okapi.5 k8lpn2 dm9601.ko 49bff73cec852f6fe5bb575a35a8885f7925dd5c331e4ce3b8e417b0ad5e37de
5.4.268-223.29.okapi.5 k8lpn2 lan78xx.ko a68866ef66e5833a79abe1f54f0f639a80eec9ab23fd171c51962ac4c2e16e02
5.4.268-223.29.okapi.pine.4 k8hp aqc111.ko 515fe0789e292ed6a7d79a3d43340a3ffda0792f2bb118d000d79001af0f9f40
5.4.268-223.29.okapi.pine.4 k8hp dm9601.ko 3f13934f25cfd43b88e0562c966da24f8f279e0ffbff8f177d93d423736f2810
5.4.268-223.29.okapi.pine.4 k8hp lan78xx.ko 767e5e0226d6193fa3be9e89fd6a37043b16c38c0bcbe707016b692dd2052207
5.4.268-223.29.okapi.pine.4 k8hpp aqc111.ko 5f1132638258618804359acb6103f448e9326cd6b11c34e7f42000bffa8a2cbf
5.4.268-223.29.okapi.pine.4 k8hpp dm9601.ko f95203496ef91d49ae0ddde00d9c36249e44eaec2f891d648dab9825a1ec1e74
5.4.268-223.29.okapi.pine.4 k8hpp lan78xx.ko b246c42d0090b96cd658e32bff5b44e3075d033381c41a7cc6891c67c13e2b19
5.4.268-223.29.okapi.pine.4 k8lpn aqc111.ko a960e81e0784048a590403210afcd814b798515efeb1899688b1821d48499abc
5.4.268-223.29.okapi.pine.4 k8lpn dm9601.ko 221992e79885f70893b1c496a136f94c81be2ed79eb6da532fc923d9cbb09a35
5.4.268-223.29.okapi.pine.4 k8lpn lan78xx.ko f512f4364f3f25751c19d7ecaef7f9c7e067f36411b0962087d926816540f59c
5.4.268-223.42.okapi.nmrm.2 k24t aqc111.ko 69fb49663e4aa3e390fe2dbddab42560e38182d4a06b2981c7f87990949c0a3f
5.4.268-223.42.okapi.nmrm.2 k24t dm9601.ko fe6057f50b566218dab3d810af4159f34409e740aac66e65bc3deb021236d2e6
5.4.268-223.42.okapi.nmrm.2 k24t lan78xx.ko f8b7d05867d9c1fb8f939061011f1284128b22dc030cf646701f67745e4dda5b
5.4.268-223.obr4tv.42 k8hpt aqc111.ko b8526dd0f7a94ac7e2a98456940c0fef27b6e80c2316879d7dda2079f99cbf01
5.4.268-223.obr4tv.42 k8hpt dm9601.ko f98cb848aca6495979f88a04e75fd4c69e2c7c351e33dc0eb87e1742a23a354c
5.4.268-223.obr4tv.42 k8hpt lan78xx.ko 7d3b707a8234463c614a15fc7af274777c384c541fc852f41bad154666cd56b3
5.4.268-294.15.paparoa.3 k24n aqc111.ko 4ed37b212d41c2b5df9912eeadfa78fdc7badf8194f164b985bfb033f9afaeab
5.4.268-294.15.paparoa.3 k24n dm9601.ko 9d29ff57ff84fc48c61b3371eafb713323ea4e6921609c481ed0bb84c0e9b0e3
5.4.268-294.15.paparoa.3 k24n lan78xx.ko 4baec56ae0524c6e8b6520cb0033b5bed6b6eaeea615ad784886c8e59832d533
5.4.268-294.15.paparoa.4 k24n aqc111.ko fc8b5b0685b611eb76a2916955fbc5ca30c47991b11f2335266b9b8d8bb46349
5.4.268-294.15.paparoa.4 k24n dm9601.ko be024419496d18ecfd06af5f371dbdf19ce715a59c01ac32e34d80d6c192f373
5.4.268-294.15.paparoa.4 k24n lan78xx.ko 846f1d0077186e4aff4bc2e8f67ccf32d698cf4ab65be8e0421cb3aa5a0b6124
5.4.268-294.15.paparoa.4 k25lp aqc111.ko a413ae67df04d61b410e66d77414bfd4d9518b38f3b4857fa06611c861801198
5.4.268-294.15.paparoa.4 k25lp dm9601.ko 18e4aece3ce10f4b13b2332a20bcad43eef2712d57cb8f8ad2d7ef9a94eb7cea
5.4.268-294.15.paparoa.4 k25lp lan78xx.ko 073655cf238301bc86e6a6cae89041d8450b7f03a42e7b22b29c021aeff2760e
5.4.268-294.17.paparoa.pine.2 k24 aqc111.ko 5b66409f73c6b0cc73e24fe102b38f3c8af58caa160e7591fbc9c926839e0e26
5.4.268-294.17.paparoa.pine.2 k24 dm9601.ko 249ac4d3b4206d2b487c7791dcb65b4f34a94a045d686da8e5517d3c1ce61e05
5.4.268-294.17.paparoa.pine.2 k24 lan78xx.ko 7946f663c95eef82ff74e7190aa24a0cf630796200fd1ddbd3ddf8ab99317083
5.4.268-294.17.paparoa.pine.2 k8hp aqc111.ko 04dffc4059041228625d3811c61f6fec2ab8a24d212a6d24fe489e1a24969f2c
5.4.268-294.17.paparoa.pine.2 k8hp dm9601.ko 7deaf7f7be9840d6febbe9dd077ce311516435bd83db77889b28454b78497d63
5.4.268-294.17.paparoa.pine.2 k8hp lan78xx.ko f07afc3e4a5ce0b0e1ff95f7d33923ba611eddae79d586d104bac7220b298391
5.4.268-294.17.paparoa.pine.2 k8hpp aqc111.ko c6e01634deb0793b610c4632eabff26f7e113059595c065a2a7657e81ea41222
5.4.268-294.17.paparoa.pine.2 k8hpp dm9601.ko 412e4cf27bf3793e65072a4a0afc2c768a593f7b1f450ddfc58992208ea21827
5.4.268-294.17.paparoa.pine.2 k8hpp lan78xx.ko ae104f27be7b0e5acf937bc9728caaac0b4a08e56c935673e38fb48a699d7431
5.4.268-294.17.paparoa.pine.2 k8lpn aqc111.ko b2e74c7dddb761d13735ef6019dee03eef7921911fc2f6c8340727479ba246eb
5.4.268-294.17.paparoa.pine.2 k8lpn dm9601.ko 0d99ca31d25f57e888683aa7705c76a2948e6e6397785a3b3bdb024a9718ec40
5.4.268-294.17.paparoa.pine.2 k8lpn lan78xx.ko 8f70feb7cd8d72d312c5da934db3f48ac9e481ca3a6d9067fbececccc3f7939a
5.4.268-294.17.paparoa.pine.2 k8lpn2 aqc111.ko f4e9ee0fe5d59f759a71fa17e2c5d9420b744014b6285bb06d82a91dce55e93b
5.4.268-294.17.paparoa.pine.2 k8lpn2 dm9601.ko 76d061ccaa73aaac3ff71dc546cf9f6bcbd0f9b7d611d588a5f49f33e4a1c7cd
5.4.268-294.17.paparoa.pine.2 k8lpn2 lan78xx.ko 761e34ba56ab0484e382d2d0d9f8375990b15419799e184731272ede5c64c693
5.4.268-294.24.papikonda.2 k24n aqc111.ko c24976d3236e7d8ca36a85af2a11325ed5da870f8843a043d27478dc1f3a430d
5.4.268-294.24.papikonda.2 k24n dm9601.ko 3cc977efb9bcb7adf5a51e1bfba651c949f3de41c65c16feadfe47dd6c575ec0
5.4.268-294.24.papikonda.2 k24n lan78xx.ko 84e96f2297de55dca38f9041260fc5e054662e06d52a5166b0ff286d5a689363
5.4.268-294.24.papikonda.2 k25lp aqc111.ko 1c40ec26711accbd7dca763e88fa0a9f36d443f0feb499051f6867c9f5993e5f
5.4.268-294.24.papikonda.2 k25lp dm9601.ko cf71b9abf9fb8b92ba6419eda33858d74840ec299e00c2297f8fa8a3de9e728b
5.4.268-294.24.papikonda.2 k25lp lan78xx.ko dd0bf7590081de65043f5471af3c5dcfdded595d648956f3080c9e26fe1cb2e2
5.4.268-294.24.papikonda.2 k8hp aqc111.ko 3f453ed44878450fc3958842d9113317de25e1b48f8032fe82a4f14bf2d015ef
5.4.268-294.24.papikonda.2 k8hp dm9601.ko 99d211281c84260bd21990b95650f03223d08f2a12c173a2e4c864b63f44c2e0
5.4.268-294.24.papikonda.2 k8hp lan78xx.ko 307cb2d8792dbf6d6ad6e1e0694973b3f96a68608687a648bbd84b6e4c7e2dd3
5.4.268-294.24.papikonda.2 k8hpp aqc111.ko 35a6931b651441dd896c4323e12e44a7d1658107053ff2d46be222b8e332505c
5.4.268-294.24.papikonda.2 k8hpp dm9601.ko dd8c3969fc0c9fc935ca4667e8ce46794197320803fc9bc1f9e07c9ec94cfdf4
5.4.268-294.24.papikonda.2 k8hpp lan78xx.ko 65454c3dfa97cdd95279b6444895b17d21f6a7787cc29367849c702bd25ca212
5.4.268-294.24.papikonda.2 k8lpn aqc111.ko c3192eca5e75d1f5eca195f48e10ae435d799147077a727aca8d89e9647dead1
5.4.268-294.24.papikonda.2 k8lpn dm9601.ko 0f95dbcc581c6008c13c9f1e411b1988a3ed7706814ab72e23758a24be57eb64
5.4.268-294.24.papikonda.2 k8lpn lan78xx.ko 785eacd0cfc15f9af9946befb633df724b8e7e0fb18df30bd4da29e6fcfa7171
5.4.268-294.24.papikonda.2 k8lpn2 aqc111.ko 82b0867dbc38bf7c81de5abceaa96cdcbd8aaece3f0c67554a8fc73e02dc9562
5.4.268-294.24.papikonda.2 k8lpn2 dm9601.ko fc710ec0f8307ef29edc5c6ba74663d39013437db8901f82844daf936d0c6ec0
5.4.268-294.24.papikonda.2 k8lpn2 lan78xx.ko b2e87da296ad272a17ca7c0953c79152dd0e2302f53bd41fd4ed7ff8636fdbd9
5.4.268-294.ptl4tv.24 k24n aqc111.ko 031073d80a1c78b2bc2ec666be11853c37bdf2747028428189f801360700961d
5.4.268-294.ptl4tv.24 k24n dm9601.ko 64d22e00c8f80c3dc53fed95dc996efdafb7a977af38066223378c9e47dc1a75
5.4.268-294.ptl4tv.24 k24n lan78xx.ko 89173d9d6f8e6851d11ae70e8b086395474b5e13e58666214e1025d539a56beb
5.4.268-294.ptl4tv.24 k25lp aqc111.ko a91fcd3da9bb1fae373db8813ca4751267fa9317ff4e32dfda79ec8e6c3eabef
5.4.268-294.ptl4tv.24 k25lp dm9601.ko e2a678814951af79826760ba08f9b028d7f88e49c5c37fb0fd2dab48895268b4
5.4.268-294.ptl4tv.24 k25lp lan78xx.ko 2b06dce3c6ecbcdb8ba528ce51dc04f3931add55b739c94add624643689254ce
5.4.268-320 - aqc111.ko 7ee11e7e65bc83f6f2958b60356ed5dd731624a7ebedecdc419491b868086784
5.4.268-320 - dm9601.ko 19e568d8ca266bac2b9a75f8ac9ae6b9ff72f87eaf45b4b337bb655ce83b6a16
5.4.268-320 - lan78xx.ko 6deb8bac8a564a083f703653aa192e094ca1d561c40301ac750dc8dc512871cd
5.4.268-329.ptl4tv.2 - aqc111.ko 0336bd70566e72a418c201532c300d736c3a2b080044dae7a5cebe6652b2b6bb
5.4.268-329.ptl4tv.2 - dm9601.ko 6dc9b71cbeebb5a45f09c817777b6f4bb8db8ab4e3678635ca1b0c0ff177b3ee
5.4.268-329.ptl4tv.2 - lan78xx.ko 14a2ef530ec8cd2e53f65ac8bce344709c773d401a4a60b6ab9fc68c63e6d824
5.4.96-115.16.mebbin.1 k8lp aqc111.ko bc7f69bc99164229c8609153c7b561ea0c3e556772ee0a3392b7e4bace53ae16
5.4.96-115.16.mebbin.1 k8lp dm9601.ko bad7256273b673a7ff4a6adcd3284bfaab39b23682b5c4d04c034589f3300f79
5.4.96-115.16.mebbin.1 k8lp lan78xx.ko 85822af8786c34c7a94ece2aa2604e2e5437f98106c6385188ca82b264295d78
5.4.96-115.16.mebbin.2 k8lp aqc111.ko 6f25c35cb1c7239ff425a9298d187745a0a835a046a24eceb48b608db69e8efd
5.4.96-115.16.mebbin.2 k8lp dm9601.ko 3569bb3e2d1a55ed1e7c389185289a1c69f8f5bd3f5803fde989ef8b825f3399
5.4.96-115.16.mebbin.2 k8lp lan78xx.ko 9ca6d02c6636059b0f6d08e049a733abe1b415d5c284c9f42affd160f36bb226
5.4.96-115.22.meru.2 k8hpt aqc111.ko 973ffc27f5335f258911ad561817588fb2b47fbb5b32b1a83570f65f78dc7fdd
5.4.96-115.22.meru.2 k8hpt dm9601.ko 4f6f678d04c671dd36d73c9f3e8099d7790d2dc3029ead27fc6eb25943f48b02
5.4.96-115.22.meru.2 k8hpt lan78xx.ko 9cfc1d09eaa8a3d956ac65b4b0e435e731654f3301d1b2780dba9d28055957f0
5.4.96-115.22.meru.2 k8lp aqc111.ko 28dd6d18216a0bf449f175f05aa788fd4b61caf5fa005b2cc1bacc43e9008869
5.4.96-115.22.meru.2 k8lp dm9601.ko 82430709383f56f394b1fc746fe24231fab9c94fdb7f0b03492f90a1a8ce1d2b
5.4.96-115.22.meru.2 k8lp lan78xx.ko 51166dd0850e4627bbdcb476476062753ee07f011a4f56119fbd771842358537
5.4.96-115.28.1.22.mirima.2 k8ap aqc111.ko 64a8f2deee594984f1985ba43ee1ef84583c85f3f506e7feb6477f1a38c0a310
5.4.96-115.28.1.22.mirima.2 k8ap dm9601.ko 5aafbc69ae9b9426f5817ed28a055ab2d3c47d9ec014fc65cb5385668a36747b
5.4.96-115.28.1.22.mirima.2 k8ap lan78xx.ko 9aed686def3b4bff5af9fd8fa32b69778e64eaf2b0f921c20fa8bdba0e34f891
5.4.96-115.28.mirima.1 k8ap aqc111.ko ae1a11527c5682d12e089f0647dc2d8f55d3b5a083e27c4ae0834d93864aca39
5.4.96-115.28.mirima.1 k8ap dm9601.ko 40b6a146c4deb6a2f303eaefeb784c34639bd4ce62e7bdcd180f9228f58b33c5
5.4.96-115.28.mirima.1 k8ap lan78xx.ko 94efba0e2b74815e0f0487baf25523451c0d98f67f7e29ddc9bfa4a9ff403629
5.4.96-115.28.mirima.1 k8hp aqc111.ko f3ca2e24ce916e4dbe74f4a3d4ef9c15c8ee78e70e02826700c159e1cb991530
5.4.96-115.28.mirima.1 k8hp dm9601.ko 907d053ba0b3b3417dc4b9a1e0f4fd0d20cd9b1c0bff4022223cca3a50ecdfa8
5.4.96-115.28.mirima.1 k8hp lan78xx.ko 219e290044a35908eb77bdebabd3557b5fae567983871e77e333ef63c9e7ea0e
5.4.96-115.28.mirima.1 k8lp aqc111.ko d2eab394d0f5d1d180626ec9c9b1c46cbf549e854f842efefc84fd8ecde4df57
5.4.96-115.28.mirima.1 k8lp dm9601.ko e3c7fd6b754d970201a6b81b7ef1804f66bc92d34daf69ce49b7af40c1d9d22c
5.4.96-115.28.mirima.1 k8lp lan78xx.ko b58cf2f43b91754ede3b3fd011238807172b1294311a663134b7d17f44212cca
5.4.96-115.30.mole.2 k8ap aqc111.ko c7ce9091dcf9679d0a6aa7f46f5586e6450562f3ef37a8cc683a1ed1f406213b
5.4.96-115.30.mole.2 k8ap dm9601.ko 5dbcc935982b579926c7d5cac16fbe9b8d95b277dc9f5b9dc342d1aae032248a
5.4.96-115.30.mole.2 k8ap lan78xx.ko 2639832539720d4e275d75b87b90f1cb3cec3810a73b829d7e3c186ded8797ec
5.4.96-115.30.mole.2 k8hp aqc111.ko 7ef145618208e885f118cf2f835c23340e6524fea5a5561ce814af14bbb5f1ef
5.4.96-115.30.mole.2 k8hp dm9601.ko a41a7d84f56aefca359aaeb18c893b2c7e8fdad026ac0ff62a4e72b6b8b3dc3f
5.4.96-115.30.mole.2 k8hp lan78xx.ko 5691897b2647c87dbdbfba68ec5bca8106d3080d18b6e923b048aa7438759f1a
5.4.96-115.30.mole.2 k8lp aqc111.ko 3941ed20b06f285deae600f08fff9d954d816c15d105cd93084ad36847d2edd9
5.4.96-115.30.mole.2 k8lp dm9601.ko cccd72d2d78ab1ea358b270ecfbf067b5e73a55751f8bd422b420d2a6d8c1434
5.4.96-115.30.mole.2 k8lp lan78xx.ko b5ea8692e76285410326cd79d610f1066b65882f57613171bbf599b96d8ffbf0
5.4.96-115.9.marine.1 k8lp aqc111.ko c11f870fce1349554bd819a15a6da4bd732b8f702c8e7419181ee2675f000461
5.4.96-115.9.marine.1 k8lp dm9601.ko cb821b2386c2f502f9be494bbac40b80e2ff92523a7bb89160005e1b2e169a47
5.4.96-115.9.marine.1 k8lp lan78xx.ko aa35f9ea8f421d75b50243ae5f3c0851781fd3e14338641371fb30b370379375
5.4.96-132.40.nameri.2 k8hpp aqc111.ko e75b6d423ba9c5526c015a20a256c15e4cb4a1e0af4fc9874855816c8004aef0
5.4.96-132.40.nameri.2 k8hpp dm9601.ko 8443e4d3eaf9c6bf671841539c8db06d0ece2d9359fa29f6f76c2a41ff77e4d1
5.4.96-132.40.nameri.2 k8hpp lan78xx.ko 7215f6d6278851c20c9d09dfb55345fecaf8121f96643edb46539813b9d791ad
5.4.96-132.40.nameri.2 k8lpn aqc111.ko 06b5b6aa9c1c0eac254f8cc341974164f1353a96eae211266237d2c30bf82996
5.4.96-132.40.nameri.2 k8lpn dm9601.ko 1aab921f8d670d38511689ad3500bb79025690a43f9fde2a19f7c58b8de367fa
5.4.96-132.40.nameri.2 k8lpn lan78xx.ko 242dfd9f9285713210d7fd073f5fefc6f05af141442b44d4d5308e3818abf696
5.4.96-132.40.nameri.pine.1 k8hp aqc111.ko d947f13c31cb71a7aa839ba140c388ac337f4d674ef619bad4a89754ee7e0ac7
5.4.96-132.40.nameri.pine.1 k8hp dm9601.ko 43ae2d91aabcfe31d3ac3c0b5e2a10a77c39da52ff700f363572786db68b5492
5.4.96-132.40.nameri.pine.1 k8hp lan78xx.ko 4728e0d519081d4f2615fc96b2cc2f7b0ce10ac9bc6fa24fb0bb71efa29bea04
5.4.96-132.50.namtok.2 k8hpp aqc111.ko f22e2d0cba9180b11c851cdde07844d1f19ae0ace95b771ab19b7282bb025805
5.4.96-132.50.namtok.2 k8hpp dm9601.ko cb36350991efca8a99f77a0a809634b88b5ded4df74a8f876b9bc49978187ba3
5.4.96-132.50.namtok.2 k8hpp lan78xx.ko de465d71ee9ac3401e5793079538e5ee967bb2fd01de80bfb4e3366da5ebc398
5.4.96-132.50.namtok.2 k8lpn aqc111.ko ab2a8133491e4f0818258256987d325256591e23036b821e195b67f606a2f898
5.4.96-132.50.namtok.2 k8lpn dm9601.ko 077f8ead0ab7681d551ff795e1ef385f1563227018a32483c0c92d11a37865de
5.4.96-132.50.namtok.2 k8lpn lan78xx.ko 8ec11b54bc11cfbe2dc52b37e972415afc6942ad8d49795d8cd45e3d8625504d
5.4.96-223.29.1.okapi.2 k24 aqc111.ko 9e5f83367336e0145eccc701964535b0052493db00e2bf9950f29b4a831c26ab
5.4.96-223.29.1.okapi.2 k24 dm9601.ko dfad8626a029ba28bee99e53e34dcc49cdefc6f1378fb652090c00dea3dc2196
5.4.96-223.29.1.okapi.2 k24 lan78xx.ko 4e2d0d9f7fe13bf9af12e83273a26d9a9c1ecc605eaadccf255b3a02cdd69cd0
5.4.96-223.9.oeta.2 k24 aqc111.ko f627fac3ac757b7dc6cd89accafeca7495a663e35dea43ffa5544a60a211e76b
5.4.96-223.9.oeta.2 k24 dm9601.ko eceb6623534d571f869ebadaababebf1da7fdfa246603a233c5bf47d869280a0
5.4.96-223.9.oeta.2 k24 lan78xx.ko e8957ab53f3c096be2da072be2a2ce5e36e2834c55f606c0921864dc3c7f8b06
5.4.96-223.9.oeta.2 k8lpn2 aqc111.ko 71a506d1d4489d63cc2590b9dcfd52cee957e53908d37455e5a6a41478cf1cd9
5.4.96-223.9.oeta.2 k8lpn2 dm9601.ko f21b48577009efc08fec44470addbd40a76ce2e2568ed1ba2679f94d4a19c17d
5.4.96-223.9.oeta.2 k8lpn2 lan78xx.ko b952a368eeb4b71eeca34e0ad12d2fd324258e1c6f1e8ead14804701fb707ec7
5.4.96-223.obr4tv.29 k24 aqc111.ko 69d383bff92f0658d48e559784bf188841879605194f8a8e5bd0c144ed44ce41
5.4.96-223.obr4tv.29 k24 dm9601.ko d6fadeb8edb4c32a68293dcd96e17585927668fa0d1dfe398a5a200c249c9380
5.4.96-223.obr4tv.29 k24 lan78xx.ko 0e82f33bda11df7a4398daaa2d8ff2dac12dafb9fba46f7b63b56519b81e2d6f
5.4.96-307 - aqc111.ko dcfdfac6dc301cc247e681be19c4a2c3c5bd0cb192292b44f0d04712260a8684
5.4.96-307 - dm9601.ko 57e5252eac265b8b1d442c2c3b629087d1b2b28252a61783abe6ca274171d556
5.4.96-307 - lan78xx.ko a59a9d2af8d2a673e5dd7d228cd78b1b0d8420fb2a44ff50591d00f77d947ee8
5.4.268-294.24.papikonda.2 k24 aqc111.ko 3959879213f72638e546da73dffc50678700238912a56f33d5112cbfeb198daf
5.4.268-294.24.papikonda.2 k24 dm9601.ko d682e31c6b36b29bd80dca2a65a3af88cbc0ac61d2c97f32d72af44cd306f121
5.4.268-294.24.papikonda.2 k24 lan78xx.ko adc995220f60b5dc3102e0f91f2aa8f3860d807ebe3c6506971ec16257f9903b
5.4.268-329.ptl4tv.5 - aqc111.ko f0ae71e08989869d421ed95805a4289882dabcbddcfe5be9e385a4251f55538e
5.4.268-329.ptl4tv.5 - dm9601.ko 96d1aa4303097d31b900334363cff4712473efad7a37946ec2365c0a5d0c4f98
5.4.268-329.ptl4tv.5 - lan78xx.ko 24ef5be91a809b1e7f80c7ab5a90aac2d5e910fed1a92820b5891445addc8627
5.4.96-934.mlt4tv.17 - r8152_oot.ko af1ae12bbffb42b2f4fe342309e92a5cab781fc59a605c6e9e89521b712cb964
5.4.96-934.mlt4tv.17 - r8152.ko ace00688f2b7d63545921a64e48c7d123581d1b06ed98f636a054b7ad2652615
5.4.96-934.16.1.mirima.1 - r8152_oot.ko fc28abb1bc27b03fd332c384b2e037bd7f897d5779fe4976c02decf593f9882a
5.4.96-934.16.1.mirima.1 - r8152.ko b7d038d7ffd13ae02ce09ce1f0fe8225c63b13cbab33df1d3e7980dd9ec8ec39
5.4.96-934.mlt4tv.17 - usbnet.ko 14690e0215980eab06b741047376f66a28049647527dd9a9778cd5ed28e824d9
5.4.96-934.mlt4tv.17 - ax88179_178a.ko 70f527bd331942df1482cca8c263610f96aa486b211daa22cee4bf58d5e92def
5.4.96-934.mlt4tv.17 - dm9601.ko 7cd82d8988ab1ce916ec349628cfa124286d61debef5a26f21db97e9403aa7ea
5.4.96-934.mlt4tv.17 - aqc111.ko 90451b94ed5f520005959edcb85fae2eadd3521b7fc197c375029df179056ba2
5.4.96-934.16.1.mirima.1 - usbnet.ko a077664216fe73332e924f35238456cf1ead89cd240306d4c2a8867046b177e6
5.4.96-934.16.1.mirima.1 - ax88179_178a.ko 8987a6272a75428180b6888ffb934ec641bcb83102b76035f59fc6fd21b3bc47
5.4.96-934.16.1.mirima.1 - dm9601.ko 952d96d5def983324326c5cc4af4966dc4fa245c6de3a65d52e4ef900d5b9818
5.4.96-934.16.1.mirima.1 - aqc111.ko 73b4376746d66a6d3614c5b05e836616b78c5bba19f315c6dce98e4affc0a7dd
5.4.96-955.20.namtok.1 - r8152_oot.ko 848b4b1a3127038ba3578a20b994e41bfc76f5597f11358712f8643bf2c38389
5.4.96-955.20.namtok.1 - r8152.ko d89876a4e0999ef524d7318512c2ebe71702ed702689bc4709a0e89011c78868
5.4.96-955.20.namtok.1 - usbnet.ko 684bf8c7e09b54741b1bb4310bf674149f07879184d8b1d248dd53746d46b399
5.4.96-955.20.namtok.1 - ax88179_178a.ko 28b9f70e43ff3a2883391835f46c210e538ccd7582984a9981002acac55d90c2
5.4.96-955.20.namtok.1 - dm9601.ko 0f466851e6383c81a278d96da25e43c476a2f77d8f9fa7cdc5b1983cbdee0672
5.4.96-955.20.namtok.1 - aqc111.ko 77c9b4c8fd5ceb05ce43fcb699be2b53fc19f724c3d24bf89983fd2d2c623d30
5.4.268-966.8.4.okapi.pine.1 - r8152_oot.ko eceadb6d19630fa9682a7766817a8c8432e9656c14a2c696e7d4b881b2c4328c
5.4.268-966.8.4.okapi.pine.1 - r8152.ko 77617409da691d863895b7d1bb83020aa1147cefc213ccf713338028fdd415a6
5.4.268-966.8.4.okapi.pine.1 - usbnet.ko 04a8ed503133e48008fe6885793473762f1e5b4dd5aeb68fe7d3f6137315ecfd
5.4.268-966.8.4.okapi.pine.1 - ax88179_178a.ko f9aa1744730f05f31e4a3df8dc48cd0801d9880cb6c66850492d5e35d2a40abd
5.4.268-966.8.4.okapi.pine.1 - dm9601.ko cd1f50be9afdf5ae1637ec17b6430f30e3927cb971c44052b92445fe7783baae
5.4.268-966.8.4.okapi.pine.1 - aqc111.ko 6ad4beb8d6131bcaf80c5b3d0b5bc6e7c6b3c7aa0be4cb0b08f358d22f98acff
5.4.268-966.15.ptl4tv.8 - r8152_oot.ko 82b96ceafa0c85576b16b50ba29723dffae808cbd9cc58b1cd4beef97ffae358
5.4.268-966.15.ptl4tv.8 - r8152.ko 9ca46a97bd884a58d46dd069bd44b4ffa3bc32cd68b864600fc77d2bc210a4e8
5.4.268-966.15.ptl4tv.8 - usbnet.ko 6c03c12c83626aa08537e9e4c1ebeef272bb4f2beafc839500db18be15b764f2
5.4.268-966.15.ptl4tv.8 - ax88179_178a.ko c5fa210fa6081566433c3019cf15a42a855c7a8796ccda1347a9a2fb08fa2da5
5.4.268-966.15.ptl4tv.8 - dm9601.ko f5b592e7fc77efa8ada66f93ac78be35a54bc4ffc481b73eb6a5e3fc5c839f42
5.4.268-966.15.ptl4tv.8 - aqc111.ko 1bc3cf524723f6445578ed52288a1b83af3b094b4030f77b33f6e03e4ed29f67
4.4.84-899.kcl4tv.19 - r8152_oot.ko 3aa2dcf4715215506c4074b5a818e102d3323a1c03b41d8c0042465cd9600afd
4.4.84-899.kcl4tv.19 - r8152.ko 1f4c77b119d249c4d8df9c05ead4c33a4fcac38dee8569eb6353d079163adc3f
4.4.84-899.kcl4tv.19 - usbnet.ko 8503c66e503726533ed39814ce81aa8f54a54836838c1843a1f9aa50572f3eaf
4.4.84-899.kcl4tv.19 - ax88179_178a.ko b619cf5376b790df0820783f9e0bc1220bb12ce6f781dbb08ff1a70069167c0e
4.4.84-899.kcl4tv.19 - dm9601.ko bf7c15f0a0692e84fe1f4c88b473995240b556dc60c00d6d9093a84c546e16d1
4.4.84-899.19.koli.1 - r8152.ko b96d7c77b32ef351f7aac682379bef30fa4d9f116fb5e3cde90f31d5bb62d94e
4.4.84-899.19.koli.1 - dm9601.ko 33b082bcd5c20961200939ffcf09492f4211bd30d0dda2fd7871f8e12d3f3106
5.4.268-955.16.nbr4tv.nmrm.10 - r8152_oot.ko fc9679dea933b32addb7c13d581a7cde6b3d176dcb5c4f7e13762d5b15d14cab
5.4.268-955.16.nbr4tv.nmrm.10 - r8152.ko 18500334964272a9e59c34718890a765502c6f1b7bfdd578ad6aa1fb88cdb370
5.4.268-955.16.nbr4tv.nmrm.10 - usbnet.ko 377d40c26e4fdac87ecb1fa8d3bd7bab002f571691f0e5de45e52758dda76c4d
5.4.268-955.16.nbr4tv.nmrm.10 - ax88179_178a.ko ae2e45f83d9dcf2371d634fe00981afd093b94dc78f7732439a272d108da79c5
5.4.268-955.16.nbr4tv.nmrm.10 - dm9601.ko 7abbe41e5a84d2e7225dc00c6ae0e049842e436f407324caaf53ab666a335d14
5.4.268-955.16.nbr4tv.nmrm.10 - aqc111.ko f0f7fd57031297f28e578e8cbae1e38617a7d77e4d68080101a70e1e30d72a23
4.4.84-723.kcl4tv.20 k7lp ax88179_178a.ko 3341829573726a6cc359078577f1c4651c6ca541deef3baf04083f7fcd12f58e
4.4.84-723.kcl4tv.20 k7lp dm9601.ko 58e26bceaa0f48e5f2703984b526747af7fbf344526e4e7f708e34039229a3ce
4.4.84-723.kcl4tv.20 k7lp lan78xx.ko 4e2f06b71522a8aac2d3db98e940ea5e66ad3238c46f2e759cc2958b0cce9ae5
4.4.84-219.jcl4tvmr.6 o208k r8152.ko 683f671f1160f63b0a8eb227269aee6b9c048f781c24693e106304a69e45da82
4.4.84-219.jcl4tvmr.6 o208k r8152_oot.ko 3c7318f557bbdc3ca92227c539a2242839492fe86efd0188e043f0e0f90d3fb6
4.4.84-219.jcl4tvmr.6 o208k ax88179_178a.ko 0e235b753eec6dca936a874b83a35f23f2e44460705190991f819ef177f53b6b
4.4.84-219.jcl4tvmr.6 o208k dm9601.ko 176a606d09f670a3f64ae8588acc74a42835ac6ffb5021214529c1d2060393cb
4.4.84-219.jcl4tvmr.6 o208k lan78xx.ko c0edae429e7ce2120ffc0947e8c00f4b2738d0aa892bf374229e528ff97befc9
4.4.84-229.kcl4tv.6 e60n r8152.ko 456fd387dd142902b41a49187e1645c2a0dbcbf72695c4a6f7ec50bdad512a27
4.4.84-229.kcl4tv.6 e60n r8152_oot.ko 0f93773025026cf4e1c965d67a7ecb807db95b5d6eb5f2a20b116909bb4634c6
4.4.84-229.kcl4tv.6 e60n ax88179_178a.ko 2b5222bc633743883b1914e1fb68256a09fb57d5f6af2575e6216d891dba4a22
4.4.84-229.kcl4tv.6 e60n dm9601.ko add3ac9553d3eeb7a9a604e39e54a6fdc6296d746123047bc8246c010a865a0f
4.4.84-229.kcl4tv.6 e60n lan78xx.ko 7ed83a1334046625edef87f470aed4036e0567ad9e98e0bf2017a3c774fbe024
4.4.84-p.649.grampians.k5lp.1 k5lp r8152.ko d2a36a02efa01dc0e4d540f938c6429233c04f47a65b759fb40d54d7ca9641eb
4.4.84-p.649.grampians.k5lp.1 k5lp r8152_oot.ko b8482abff0018011d2971861cb4296070f1ab849b5f59428ca53fb9918960c13
4.4.84-p.649.grampians.k5lp.1 k5lp ax88179_178a.ko 8e8c13dc3d7c0a6decf91056f460c97cc4db45d4870e217e2056af78138390bd
4.4.84-p.649.grampians.k5lp.1 k5lp dm9601.ko 355c79a031998432c4536729d2f0beb98f676606523ae28f468528ad829a6a7c
4.4.84-p.649.grampians.k5lp.1 k5lp lan78xx.ko 4ff5f1afda179bf762ddd40b5c8e9b8dc88f7c43ee15cec24e8baddb56c62d87
4.4.84-417.gld4tv.7 k5lp r8152.ko 5b31f38ec14ecdb581a58ca0ad8f5a93647219058eae33e6cb9cf546074e59da
4.4.84-417.gld4tv.7 k5lp r8152_oot.ko f00752a9ac4d6f0f32f4eb2bde34c4204178af7cf76207c5d4d79a8bd8bb593e
4.4.84-417.gld4tv.7 k5lp ax88179_178a.ko 19e90a1f2cfc3f0a3e8cfcf4786507aca04bc9c7385ad63677e5f8314d824287
4.4.84-417.gld4tv.7 k5lp dm9601.ko 355b6be0802984379e76de956baa551e57c5979e76dcdfe0245d57ebf8929400
4.4.84-417.gld4tv.7 k5lp lan78xx.ko 166c0bdd895cfeee9e46cdb24e65ec869a431d1c8a265e8dd926537ccb7eb948
4.4.84-433 m3r r8152.ko 27b5d67150b17efaf69f8280cd550880f8c946c83f73da5e9902ad6a0321a4b4
4.4.84-433 m3r r8152_oot.ko 9e2266e6d4c062e76713f367f1a0f8b5ff6cb5816792874647befe0a5ff9c893
4.4.84-433 m3r usbnet.ko b639944dc74485d01a3817b3374518545e74e4cc56d3a89c02827cb0de5f656b
4.4.84-433 m3r ax88179_178a.ko 6befc757323c52597f79534bf7008a4466288af6fadcbe974131884164be07cd
4.4.84-433 m3r dm9601.ko 044f1cece8c0dfb86bcaeb096b0c39fbc93f83e52cf06b181b78165a8ac60bc9
4.4.84-404.glacier.10 m3 r8152.ko c775213b1db67281e2ea09c9b87b1d0cd5da7835169f2760eea307981d35864f
4.4.84-404.glacier.10 m3 r8152_oot.ko a90c12ad4046093f55341891b1df75da0c142fb4ecd77aa9d2d0efb258aceee7
4.4.84-404.glacier.10 m3 usbnet.ko d66e396794044fd673925ce0516c0b14e8fdd15ef9ffe2b66e5fef05cf72e99c
4.4.84-404.glacier.10 m3 ax88179_178a.ko 8b77960cf0f7db9458ee97e610bb7c6994ebce1df41890dd0a35c22dfb1840e7
4.4.84-404.glacier.10 m3 dm9601.ko 3b3181fab35cd8a441eb598f28a328dec43821c406249adf705b9d587b973a1d
4.4.84-636.glacier.26 lm18a r8152.ko 423aeba6c26282b701736341180a99f5e04b584244729f0b5a7c314792d5b456
4.4.84-636.glacier.26 lm18a usbnet.ko 7374f9c280858f21e24d23c46a28991ee92fbfe6a9b20b4c7dc2121ce0040d43
4.4.84-636.glacier.26 lm18a ax88179_178a.ko 809bf1578308b02da57772320b9d1737d472316dc010a8ea624bc05a018206fb
4.4.84-636.glacier.26 lm18a dm9601.ko 23c57483a3ebb10e9a6723f9333a0c69964036d17eb2c4c07744ac792a12cbd0
4.4.84-150.glacier.2 - dm9601.ko 276b96fc1f8ae61fab02afa68f2c65278d7397c128173713c9e14826fafcdf15
4.4.84-150.glacier.2 - lan78xx.ko 92799ec232f1c0c680978bc95afd788eb021b1872b6ebd492d54ef78b7676639
4.4.84-432 m3r r8152.ko dcd0600fee1667a4d8c0262b3bf763afe5796657ad45ee0243b2d6ff4c17cfef
4.4.84-432 m3r r8152_oot.ko 6d066211ac18ed7106395b009ae093e70eb731811262410ab632716e39a659fc
4.4.84-432 m3r usbnet.ko 491bd1cb111c13930631ebf70d69cbd2cfeec29f9e69fdeb71bf4640f4affbad
4.4.84-432 m3r ax88179_178a.ko 4ae8a077fbce28e869771e2c5d534441dd8ee6537cdbaff0d5187d31625bc440
4.4.84-432 m3r dm9601.ko b1bbd20f24e3fd29b9c4c05b8a6f0e9672e39beba9ffb52b480166f733f914d9
4.4.3-208.drd4tv.3 - r8152.ko ebd2bfb6af3e0cad297c1e12c25332850a00b422441cae35deac73d439f8d7be
4.4.3-208.drd4tv.3 - r8152_oot.ko d4fd0ba8929b1b61550b2618b3ed885d434f38ef2e076811f7f2d1e2fde49815
4.4.3-208.drd4tv.3 - ax88179_178a.ko 44545ca9604f3ca9af5a064e5968cf4f9db1208e097fc1407ab936016d113969
4.4.3-208.drd4tv.3 - dm9601.ko 235c18e00870f39e572879146be3fd3c4011d9b0701c1fc358b70c5decb9fcdf
4.4.3-208.drd4tv.3 - lan78xx.ko d266c9c4220428bb30fa470fab7726c1bce701fdfff7e4ec3cbca8bb426529e6
4.4.3-78.drd4tv.2 - r8152.ko 0e29709c60bf63e1aca86cff204390ba271ef9bae6ca766cc373a5fe5034382f
4.4.3-78.drd4tv.2 - r8152_oot.ko 98972012d355256d764418d9c54f3b3617a0fe29f52174b82487763c1c7cb939
4.4.3-78.drd4tv.2 - usbnet.ko 911cdde2d5f1924f8c9c456981cd40a8be45b9f8ce960a1119eba543edef82cf
4.4.3-78.drd4tv.2 - ax88179_178a.ko c428de7c4970d74902af954cf12c49f393ba7a2218b0083801e8270a508282c8
4.4.3-78.drd4tv.2 - dm9601.ko 65b67b9efe9a2c5afb5e69a21596c2d970335e59db0cc040edac28d5ea7a372c
4.4.3-119.drd4tv.6 m16p dm9601.ko a4cac01d3f78868eb2679bdd59b9e872501a335c2b1e26f974f267a33d321e59
4.4.3-119.drd4tv.6 m16p lan78xx.ko 999f9df3e4246860df241612be4142ae98ff46766784934585f1aa71e31ae86b
4.4.84-899.kcl4tv.22 - r8152.ko b42d7814fadde20ffc003daf1524f639054166d9556e4cfe3c94485c91cf23d0
4.4.84-899.kcl4tv.22 - usbnet.ko 58bd91b60e69458a811e5812b38a5e816faee8f4bfdcdb4be779c6e70d4494bc
4.4.84-899.kcl4tv.22 - ax88179_178a.ko 67f38e4993c686e4e8e11452ad7ca04a16982fb15f0636d6f1ecf32bcbead016
4.4.84-899.kcl4tv.22 - dm9601.ko 38d824f4281dab8966b86406fdab116be768b31efefae8217fbc0207afcda1b7
4.4.84-723.kcl4tv.20 k7lp r8152.ko 5b85ac1b84c0b9341f9c0bb87c325d27366b565b2d4961d0ec884292581a89c0
5.4.96-955.15.nameri.2 - r8152_oot.ko b389b826854a677cb1f1d3483e6fbb0737ca8568eb2ee00d0e2500c9974870a9
5.4.96-955.15.nameri.2 - r8152.ko 3f45430b2a93708fda4701a4603a6e6c29cd1d8eecedd3eb6070cc98fca4ea8d
5.4.96-955.15.nameri.2 - usbnet.ko f43177df3e4c2aa8091e5cf7d63f66f0c727441e2e117cf9c887a49ae88c417e
5.4.96-955.15.nameri.2 - ax88179_178a.ko 61636969cc1d018ea9c9bfb3c3e5b199e0834bce0c5e64c31f4601cd86b6db51
5.4.96-955.15.nameri.2 - dm9601.ko 413acfe9e52a1d45b2c4ae411f9204df5dafa377c3f0145054bff94259dbde68
5.4.96-955.15.nameri.2 - aqc111.ko 90a53518a4dd72eee648e0a426f714a8056dc909639c6b48f0bbdcdbd946add5
6.12.44-67.18.qilian.5 k8lpn2 r8152_oot.ko ccf71f06e5b32c2ace4525088f03ed40ab64c10ef43bb700b7a1752acef0f20c
6.12.44-67.18.qilian.5 k8lpn2 r8152.ko d4727951022f5cd8d4efac9f2cfba639ad411695d2a9ba659d74843e2133cb53
6.12.44-67.18.qilian.5 k8lpn2 ax88179_178a.ko 1f1ff0e765b04051d8804faa708f68bc83cf1efcde446c33fa5052870050a1d6
6.12.44-67.18.qilian.5 k8lpn2 dm9601.ko 3d5ddd7d28abae78cb407d4f6c6d0e78c1dd37c89506c4975f489c5fdf31d2cd
6.12.44-67.18.qilian.5 k8lpn2 aqc111.ko f1374366ef075f52d925a104d3a701afed04d94c7519493d0ca2b83f4f620274
6.12.44-67.18.qilian.5 k8lpn2 lan78xx.ko 4ee178b8dddeccaa565251b67f44a449d308f964f8df221f72d0e5689d302995
6.12.44-67.18.qilian.6 k8lpn2 r8152_oot.ko 7a4f99fe12721c416af9e16ca2da5664f3ba2cc02fc9820505387d7323bccc5c"

# SHA-256s of drivers replaced by a rebuild of the same driver for the same
# kernel: the ASIX builds from LG's 4.4 and 5.4.96 sources from before
# Linux's 2022 RX fix, and every ASIX build from before the USB 2.0 receive
# settings (#62).  driver_offer offers the rebuild to a TV set up with one.
SUPERSEDED_DRIVERS="2bdda8cd0e9ba5dc4a8a8f82266d6695a71a9cb994e82f77a334e6e496253c84 352bacb1a20a3de1931e5d40c790eb86d1875463df03ad57956377fc8ab6d28c 6d9e6ba60d0ceed982f2ab8d2beb26f4dab43ecdb35e52a4f331be4e4df9bfe5 ff396d3e0631c14b963aca896ad2a45e326464df95e707026265e36113946aa0 5ee303ec7ce71100ad7529720792d0807789a464e68bf17184b99eb643642f39 d86d63ae16110ba23867142af62c968a69f3e9230845aeefceb2ae1c325a631c bf0167932f63ec376d64174d8b4fb7698fc07eef95cf1f19ca9acec9252ad2da 727f2f59e7ab271b88febbde1c9fca5492d0e2c6b106723563daff6ecb2397f3 0e915333f96c755a292fbfe828ed689421661c46096b12ee897121c317631b22 08c91c63048b8efd7315227843bf34db4c11e7ea21966de509b3b9a1034bc725 d974e92d31fd83c7a03f6ab89955a7bab504379588f51e6dd40d43333b703a2f 4a3bc86a2c1335dcf2849ea9d216d423e2dcbf2d4ccefb865b10003c0c967ebb 365a58e4f3985ed47eb8323e68c1b6d137525a113834d8862a9d6185acecaaee 60756f6439644a6eaca3566c8d11b10355b78a7c837239c2bd41b204444c2094 76d2ae8749b8c5ecaf0849d5f65414fe897996342f2960ce804d37c29615606b 90ef60771f0e328675a3c36e8445d9eaa8e9ea9522744d45f63fbe79b73c3820 b74e8220efe09c51b2d36b2feea7227bab1aa011d30b059e8442260e37f65db7 5fa2abdd63d67aaaa75cc17ac0fd79264fb7195662e7568bdf617e3c45cdf5d6 29db46149c50823ea1810d3955d20c94f195bd3471b9ad4244c44030ed84d11e 6045ef1212973109a33e464f58425770640697cc7c6b838ad708663073d3b852 33e919bd94cec6e3c20921984ba0405a8fd4768d03e41a288ccfe69732e48770 b754497e8c95b7cb377c1b9b6da8fffc70825b68830c3759077ada0a6b7fc385 10db7625621ead798282fd3ba45d9afa9fb9baf6d558160af4e50871a5499b78 ceeeea4cac5d9e3301fe9bcf88ca4b22c6c52a908d7cabe1d9f74d14e528bde7 5f974eb43b9b30e59378943dc2f90fe6750b2523293f8da49188bc7e0e3df76e 403e0e6de1cda42d6bea552178e07a063eb0360957adc76fc2163e038b02b68f 66a1b88da655443ebb103caa9f4d639e5e18ccc87e1070f343627fe2625b1b64 da018ad3fa00e31a9514ab4f684ff628a6ca02f9107fd59fa342cbfc855fe217 ce4dcf5d1260deea17f92eb79c9b8bccf32726e76b0c90ffb8753e3f40b7e020 92d973078eb9021e6368d2957a169e397ea3bee10eab803d6fafd3d74aca5e64 84b3c6a1cf9a24939da08bc4bb782b9e7a734dde4ff3a2f41e0710188f0b1e9f 22a568c650178e9d8812dc65c4a7e8dc88c6311591fa2fbce8c368534d9ed6b6 b37a3e20b9da3a4d072a377f167c6e99273be42da9326eb509ef6ae3c7ace24a 478c08e5891cd2ae54c18f41e136c7924a8347bed8af65fa9968925b1f6fce48 5e08e1ada063109f903d4564e14988d5219bc6150728688221e14622143043d3 1f1e36c8a86cea8ba2dbbb01bb5e57c6766cd8ea3abfb59369a62575cc856219 79c377739f891c7a60b3998524de633e7767460ed78fc1e601b3626a24fb870e 175a793f24832a7148199327af7cb1f1e3f26c5c67d2ded4ecc568fede584d0f 4bef243a4dc461521ba69a17706b4994e2ffa0de543f3b8d386bdcb8452008a6 316a5b93461285f2b77cd776af86046a22a70ae3aedb01eec034550ad8dcece5 90427709e3b3c0768f1efe0f6b9035dfa8c678d5d9037cc6b9636fd250bd0aeb 48b58ea22f2b60397469ba56162b513891a762d91d17aca6da61c70eada28e85 8cf34aaa2f8ac689f7ad624e2371cb2d86217cc5c47486db11160b17229df4dc 582a967496f9afb96ce068078fc0938719588d43f60b7286b117f81c02d7dcfc 1278045563661738deff23f05756cca68b3411413c7b131f7490416ca4b3da72 8a019d701f814b615bdae3caec3bd46159da1dd1233392f3f4d0a080638a0d98 6750bfb5919f353bb8696638b2b2fdaf94dbc77f9a6516233459b3f560afda5f e97aac905ffe564c14738f3750bb1c7d9655e169d8eebdddf19c10f434ab2b47 07990dbaa4b28989119f1a39589cff7793635e79c17f95fb4d9979879430b0b1 e2ef00d19b2bb27c8a8415ba4dcff2d653873e80929b1851304002737156cb3c 08c1e384e8cdb70b55b7789e451a36889eb464c146d0fefcdd7ab0b94b855d85 5e863748d808c1885bc9840a6fafad4e544b452d315babb0e435ff09e8706aab 7f32ce557253bbfca1d0f756cc177590210ed0f6eea5f25602dbeb32f31b1b21 14f8e7a97f9dcbe4329538c904ddc545d3242750f313f6f57a491755a94ade1d 8e132e4cc9c6d2532a2f67ba38f2d7f844100111617cd31090dad6bbccaf2960 15e12d540ebbcdca9fa28a38850a81065b44ea9b91a9ed98b467b67b9f27158d 55da4fdec39d80fe9206db54bd2d77214315efe3fbbcd975a3c357ea7e50e415 3644fcc81c10ca618016f72d8d3c8faf0957777e3dbb33bae462698ffabfe8f8 e822c67205f92145f92ed2d4771f84ed35378d58ba79249693499c465c95bb88 05f1f7de7192fe3324af9bc9261ae653d96b5a6ca2f3abf4295385be107b022c 90a04d06f6b3be5d3e37e1769e4aa58b84d9b7d22ff10baf24c9235a2e47fd35 f69985ab51339f2cae4a854fbc0e72655d65645eab61fff2aaa8517edd7c268e 5e4a5bc14c6c4f16c6c3750b9ed9cedca56168267453c6d820ae137b69a8f0d3 eaa6f491563960ef2edd60a2629809098c041e0df432b4238b1a113eb7c5e1f6 c4190668ee26932f11013e7c10980509dd15be24c117b68bba959b55360cd67e c401189adff86a8c207c54f387818cbfd2a3ad6f959a0865b9a15df5ec0678e1 f9d78b081979c205f604113253bede1519e79fb044e7464a4bb71bdc7cd2ddcf 5dc25531a00b5f8c0bda28cbadcc8cb2fd7c0781262783ad8d54db14504798bc d1322d54c8fdfb50c674fcbc8f1312233dfac698ef37bc4b870a5db37e568140 42e7c03cee10cb0cece885806176cda8a6c2382e7487bae02dd1325135911b9e 9397d0cfe3ba60a50d89a4164fc81b0d76a9a110174d45fabcd743e555ec03b8 1f17eb1cf7895edfe1743b14ad38374290cedaa247bad33963cd211035d992c8 464c8ab0381f2a02eecaf49b2a6318ab9f81c052ccbb8513de8654b7c6b14028 273bff897780480cc1d3cf4c0ec52c2c07b59a83eebd98ff1ad8409b4d075d90 4bd531cbf8a2a48b6b3395b02c92c1aebebed77d67223e36faa7ca6f146f30cc 222c6eebe72a765838e6d707d26f8ab3ab4d203f012e2355d24e83eff99505c9 30b0d9a6327d6d3b8b878c4ac5ec82834710797215a4445753351d1adf26ebee 1ac221993f50e758c8c522f558769c5fac573f06dfe8a4072b860e0b8b53ad8d 056959c684d80e008056f46fe4403271fa414815f16438785ecdd2c67c4ae431 38c186338c538b05532fa7c6c59c401798932507b29f3cbb2588d5746e3cf63e fba0553635804a3b018049db64a31407f9c843428d82ef8a8c13befb8f2dab9c c63941580f9c983ccb792e48f9c56cfd23c02106401e00b25d35eed336d5b2a8 1416ca98f96b12b66f3c9b9ec857a8e687a7becab8219557891f700205b879f2 572f2bd48a02da12606650f7a764fc0aaa584c5173c20acda784457a10302108 cf494b1a48f69d7ac6e5f35886b36b295268e5d8e8a0a2c5eaed8d03f48611a0 fa15d4f07ac274f054cd7ad927c719e754710e3c9ce9706a137996d0466d3ebc eed09acb69098f720e253152c9c3ac4e4364982bb277d29abb1b26b9d290d24d dccd1d45c838f485b7d6efa9f55929eee9187e2c71828c206b6892dd6ee27c80 efeacddadbd0a6e51545fe857933f709414d319cc451e72375e7f2270e660937 1759a84edb2a02c95b54a27d2cc479f5345f713975268bec3065547d4adb5229 37f7c9a045d4bdad7396d6e41d05878151d1dc87d2dce7a481f7d3a488a9532b 808a20d56825604477d08401e3b9c500cc6ec9ef3c163d09f181f4a0e403f4d0 d988fde14a6535903ebe754d8c0325e1ccd0e7c717d5010c028d509f4a3fb751 6d10c8c0f415d1db61cbd6e4c98525910392e344be8afa9e175310272e74ce29 eb077e57363523baa40294f41a9009359e7e007ca3203518cd291967a26f042d e4d17254b0cb9c24acd329e2a53747a2ce5b80c48d21832c33d74bdccba727ca 71479314712ceb38185956f3b36066807c754f984661b0f070d1e1ac4c58b9ac 176c4a7073c5984e27af07a1f0a9e2053a9920746024b044ec9655ccc96e150d 0fa99bb7eccc05d0337d93dfe5a086f5af8d63889d50b36f4992da8fbf58457d b1a88f2702d81aab0cbbd907b4d0190fd11ee651bce834b4ac5f3a797bbe7375 dcd104387b4fea60b7ade6141a4dd09ee77d899a87a4fec622905cd79152445c f854b0525324259c51d6cc9e01bb758867737764b20cb98d196991f9af7f14c3 2e3d81c52685e6faf76ecb96f8491f3d4668ad0138c8e1c212eeea78579f2577 cf19c36f39e1993513e24db8f7a33bbd62ea93f32cbabfbe29e3a1a70f58ef34 a455c77b3fac24ff2e847e65bb46af34a9a64e2099014b11135dd92dd12e4081 60799d81f620009d8955090b8b0528fe7eee28635fde79c4401d0c4a002196e1 24e45339a06d21c4d530a08e418ca115d663b9e07b93afcc2db1b2e0bb85b488 85eed149283b7fa70e3f5275a374b51122d5d5fe8bd4169d9202af85b7a5f330 db0902a367c93acde238cf48170cb4c48791ddd748380f8e27b99e645f545c49"
[ -z "${LGU2E_TEST_SUPERSEDED:-}" ] || SUPERSEDED_DRIVERS=$LGU2E_TEST_SUPERSEDED

# experimental_driver KERNEL: "url sha256 file folder ids" lines for the
# untested drivers built for exactly that kernel (and this TV's chip)
experimental_driver() {
    if [ -n "${LGU2E_TEST_EXPERIMENTAL:-}" ]; then
        echo "$LGU2E_TEST_EXPERIMENTAL"
        return 0
    fi
    driver_rows "$1" "$EXPERIMENTAL_DRIVERS"
}

# tested_driver KERNEL: the drivers built here that a tester reported
# working, for that kernel (and this TV's chip), as known_driver lines
tested_driver() {
    _tt=${LGU2E_TEST_TESTED:-$TESTED_DRIVERS}
    [ -n "$_tt" ] || return 0
    driver_rows "$1" "$_tt" | while read -r _tu _ts _tf _tfo _ti; do
        echo "$_tu $_ts $_tf https://github.com/ohmybahgosh/lg-webos-usb-drivers/tree/main/experimental/$_tfo $_ti $_tu"
    done
    return 0
}

# driver_rows KERNEL TABLE: "url sha256 file folder ids" for the rows of a
# "kernel chip file sha256" table that are for KERNEL and this TV's chip
driver_rows() {
    _xo="" _xc="" _xcr=0
    while read -r _xk _xch _xfile _xs; do
        [ "$_xk" = "$1" ] || continue
        [ "$_xfile" != usbnet.ko ] || continue
        _xf=$1
        if [ "$_xch" != - ]; then
            [ "$_xcr" = 1 ] || { _xc=$(tv_soc); _xcr=1; }
            [ "$_xc" = "$_xch" ] || continue
            _xf=$1-$_xch
        fi
        case "$_xfile" in
            r8152_oot.ko) _xi=$R8152_OOT_IDS ;;
            r8152.ko) case "$1" in 4.4.*) _xi=$R8152_IDS ;; *) _xi=$R8152_54_IDS ;; esac ;;
            aqc111.ko) _xi=$AQC111_IDS ;;
            dm9601.ko) case "$1" in 4.4.*) _xi=$DM9601_44_IDS ;; *) _xi=$DM9601_IDS ;; esac ;;
            lan78xx.ko)
                case "$1" in
                    4.4.*) _xi=$LAN78XX_44_IDS ;;
                    5.4.96-*) _xi=$LAN78XX_596_IDS ;;
                    *) _xi=$LAN78XX_IDS ;;
                esac ;;
            *) _xi=$AX88179_IDS ;;
        esac
        _xo="$_xo$EXPERIMENTAL_URL/$_xf/$_xfile $_xs $_xfile $_xf $_xi
"
    done <<EOF
$2
EOF
    [ -n "$_xo" ] || return 1
    printf '%s' "$_xo"
}

# pick_experimental KERNEL: of its experimental drivers, the one for the
# adapter plugged in (nothing, and false, if none supports it).  r8152_oot
# comes first: Realtek's own current driver runs every Realtek chip, while an
# r8152.ko built from a 4.4 kernel's source predates the RTL8153B, which has
# the same USB ID as the RTL8153, and never takes it over (#43)
pick_experimental() {
    _pel=$(experimental_driver "$1") || return 1
    _pel=$(printf '%s\n' "$_pel" | awk '$3 == "r8152_oot.ko"'; printf '%s\n' "$_pel" | awk '$3 != "r8152_oot.ko"')
    while IFS= read -r _pe; do
        [ -n "$_pe" ] || continue
        # shellcheck disable=SC2086 # split the fields on purpose
        set -- $_pe
        if supported_adapter "$5" > /dev/null; then echo "$_pe"; return 0; fi
    done <<EOF
$_pel
EOF
    return 1
}

# The adapters a driver file is for, in words
drv_adapters() {
    case "$1" in
        r8152_oot.ko) echo "Realtek RTL8152, RTL8153 or RTL8156" ;;
        r8152.ko) echo "Realtek RTL8152 or RTL8153" ;;
        ax88179_178a.ko) echo "ASIX AX88179" ;;
        aqc111.ko) echo "Aquantia AQC111U or AQC112 (5G or 2.5G)" ;;
        dm9601.ko) echo "Davicom DM9601" ;;
        lan78xx.ko) echo "Microchip LAN7800 or LAN7850" ;;
        *) echo "${1%.ko}" ;;
    esac
}

boot_id() {
    if [ -n "${LGU2E_BOOT_ID:-}" ]; then echo "$LGU2E_BOOT_ID"; else cat /proc/sys/kernel/random/boot_id 2>/dev/null; fi
}
drvtest_get() { sed -n "s/^$1=//p" "$DRVTEST_FILE" 2>/dev/null | head -n 1; }

# A test still marked running from before the last restart never finished:
# the driver most likely froze or crashed the TV.  Record that.
drvtest_settle() {
    [ "$(drvtest_get state)" = running ] || return 0
    [ "$(drvtest_get boot)" != "$(boot_id)" ] || return 0
    { grep -E '^(kernel|chip|adapter|folder|file|sha|boot|started)=' "$DRVTEST_FILE"; echo "state=done"; echo "result=crashed"; } \
        > "$DRVTEST_FILE.new" && mv -f "$DRVTEST_FILE.new" "$DRVTEST_FILE"
}

drvtest_says() {
    case "$1" in
        works) echo "it works: the adapter is on the new driver and online" ;;
        no-internet) echo "the adapter is on the new driver with a cable link, but didn't get online" ;;
        no-link) echo "the adapter is on the new driver, but has no cable link" ;;
        not-used) echo "the driver loaded, but the adapter didn't move to it" ;;
        no-load) echo "the kernel refused to load the driver" ;;
        crashed) echo "the TV froze or restarted during the test" ;;
        *) echo "$1" ;;
    esac
}

# The report to send: no MAC or IP addresses
drvtest_report() {
    tv_info
    _r=$(drvtest_get result)
    echo '```'
    echo "LG-USB-2-ETH0 v$VERSION driver test"
    echo "Model:    ${TV_MODEL:-unknown}"
    echo "Firmware: ${FIRMWARE:-unknown} ($WEBOS_NAME)"
    echo "Kernel:   $(drvtest_get kernel)"
    echo "Chip:     $(drvtest_get chip)"
    echo "Driver:   experimental/$(drvtest_get folder)/$(drvtest_get file) ($(drvtest_get sha | cut -c1-16))"
    echo "Adapter:  $(drvtest_get adapter)"
    echo "Result:   $_r"
    if [ "$_r" != crashed ]; then
        _ri=$(drvtest_get insmod)
        echo "Loaded:   $(drvtest_get loaded)${_ri:+ ($_ri)}"
        _ru=$(drvtest_get usbnet)
        [ -n "$_ru" ] && echo "usbnet:   $_ru"
        _dtbf=$(drvtest_get before)
        [ -n "$_dtbf" ] && echo "Before:   $_dtbf"
        [ "$(drvtest_get reconnected)" = yes ] && echo "Reconnected: yes, the adapter came back as a new USB device during the test"
        _dls=$(drvtest_get speed)
        case "$_dls" in ''|-1|*[!0-9]*) _dls=unknown ;; *) _dls="${_dls}M" ;; esac
        echo "After:    $(drvtest_get iface) on $(drvtest_get driver), carrier $(drvtest_get carrier), link $_dls, address $(drvtest_get address), ping $(drvtest_get ping)"
        _rg=$(drvtest_get gateway)
        [ -n "$_rg" ] && echo "Router:   $_rg (rp_filter $(drvtest_get rpfilter))"
        _rc=$(drvtest_get counters)
        [ -n "$_rc" ] && echo "Counters: $_rc"
        _rpm=$(drvtest_get promisc)
        [ -n "$_rpm" ] && echo "Promiscuous: router ping $_rpm"
        if grep -q '^dmesg=' "$DRVTEST_FILE" 2>/dev/null; then
            echo "Kernel log:"
            sed -n 's/^dmesg=/  /p' "$DRVTEST_FILE"
        fi
    fi
    echo '```'
}

drvtest_show() {
    info "Driver test: $(drvtest_says "$(drvtest_get result)")."
    # The router answered the adapter's ARP but nothing else: most often the
    # router still matches this address to another device's MAC (issue #27)
    if [ "$(drvtest_get result)" = no-internet ] && [ "$(drvtest_get ping)" = router-arp ]; then
        echo "The router answered the adapter, but not its pings.  Your router may still match"
        echo "this address to another device's MAC (an old adapter, or the built-in port)."
        echo "Restart the router, or delete that address from its ARP table, and test again."
        echo
    fi
    echo "Please send the report below, whatever the result: it's how a driver gets"
    echo "added for this kernel.  Paste it into a driver test report:"
    echo "  $DRVTEST_FORM"
    echo "or reply in https://github.com/ohmybahgosh/LG-USB-2-ETH0/discussions/4"
    echo
    drvtest_report
}

test_driver() {
    preflight
    drvtest_settle
    if [ "$LAST" = 1 ]; then
        if [ -f "$DRVTEST_FILE" ]; then drvtest_show; else info "No driver test yet."; fi
        return 0
    fi
    [ "$(drvtest_get state)" != running ] || error_exit "A driver test is still running.  Wait a minute, then run 'test-driver --last'."
    _k=$(uname -r)
    _soc=$(tv_soc)
    if [ "$(drvtest_get result)" = crashed ]; then
        warn "The last driver test didn't finish: the TV restarted during it, so the driver most likely froze or crashed it."
        drvtest_show
        confirm "Try it once more?" || return 0
    fi
    if sig_enforced; then info "$SIG_MSG"; return 0; fi
    _x=$(experimental_driver "$_k") || {
        info "No new driver to test for kernel $_k${_soc:+ ($_soc chip)} yet."
        pick_driver "$_k" > /dev/null && echo "It does have a tested one: run get-driver, or use Faster driver in the app."
        echo "The ones being tested: https://github.com/ohmybahgosh/LG-USB-2-ETH0/blob/main/docs/driver-build.md"
        return 0
    }
    # A tested driver for the adapter plugged in wins
    if [ "$(driver_offer)" = available ]; then
        info "Kernel $_k has a tested driver for your adapter.  Use get-driver, or Faster driver in the app."
        return 0
    fi
    [ -z "$(hook_setting MODULE)" ] || error_exit "A driver module is already set up ($(hook_setting MODULE)).  Turn it off first (install --no-module), restart the TV, then test."
    _xp=$(pick_experimental "$_k") || {
        _xfor=""
        while IFS= read -r _xl; do
            [ -n "$_xl" ] || continue
            # shellcheck disable=SC2086 # split the fields on purpose
            set -- $_xl
            _xfor="${_xfor:+$_xfor, or }$(drv_adapters "$3")"
        done <<EOF
$_x
EOF
        # A kernel with both Realtek builds: name the adapters once
        case "$_xfor" in
            *RTL8156*) _xfor=$(echo "$_xfor" | sed 's/Realtek RTL8152 or RTL8153, or //; s/, or Realtek RTL8152 or RTL8153//') ;;
        esac
        # Like a C2: a tested driver for Realtek adapters, new ones for others
        pick_driver "$_k" > /dev/null && echo "It does have a tested one for other adapters: run get-driver with one of those plugged in, or use Faster driver in the app."
        error_exit "Plug in a USB adapter with a chip the new driver is for first: $_xfor."
    }
    # shellcheck disable=SC2086 # split the fields on purpose
    set -- $_xp
    _xurl=$1 _xsum=$2 _xfile=$3 _xfold=$4 _xids=$5
    _xid=$(supported_adapter "$_xids")
    _xchip=$(known_nic_id "$_xid") || _xchip=""
    info "There's a new driver to test for kernel $_k: ${_xfile%.ko}, built from LG's own kernel source."
    echo "It hasn't run on a TV with this kernel yet.  The test:"
    echo "  1. downloads it and checks its SHA-256, and that it's built for exactly this kernel"
    echo "  2. loads it until the next restart only: nothing loads it at boot"
    echo "  3. moves your adapter ($_xid${_xchip:+, $_xchip}) to it and checks it gets online"
    echo "  4. shows a short report to send, so it can be offered to everyone with this kernel"
    warn "If it doesn't fit, the TV can freeze or restart.  Restart it (unplug it if it doesn't restart on its own), then run test-driver again to report that too.  Nothing loads the driver again by itself."
    confirm "Run the test?" || { echo "Cancelled.  Nothing changed."; return 1; }
    command -v sha256sum >/dev/null 2>&1 || error_exit "sha256sum is missing, so the download can't be checked.  Nothing changed."
    mkdir -p "$RUN_DIR" || error_exit "Could not create $RUN_DIR."
    # In RAM: it's gone after a restart, like the test
    _xko="$RUN_DIR/lg-usb-2-eth0-test-$_xfile"
    clock_ok || warn "The TV's clock says $(date).  Certificates can't be checked until it's right, so the download may fail."
    if ! fetch "$_xko.part" "$_xurl"; then
        rm -f "$_xko.part"
        error_exit "Download failed.  Check the TV is online and its clock is right ($(date)).  Nothing changed."
    fi
    _got=$(sha256sum "$_xko.part" | awk '{print $1}')
    if [ "$_got" != "$_xsum" ]; then
        rm -f "$_xko.part"
        error_exit "Checksum mismatch (got $_got, expected $_xsum).  The file was deleted and nothing changed."
    fi
    if [ "$(module_kernel "$_xko.part")" != "$_k" ]; then
        rm -f "$_xko.part"
        error_exit "The module isn't built for kernel $_k.  The file was deleted and nothing changed."
    fi
    mv -f "$_xko.part" "$_xko" || error_exit "Could not save $_xko."
    if uses_usbnet "$_xko" && ! fetch_usbnet "$RUN_DIR"; then
        rm -f "$_xko"
        error_exit "This kernel has no usbnet, which the new driver needs, and its usbnet.ko couldn't be downloaded and verified.  Nothing changed."
    fi
    success "Downloaded and verified."
    { echo "state=running"; echo "boot=$(boot_id)"; echo "kernel=$_k"; echo "chip=${_soc:-unknown}"
      echo "adapter=$_xid${_xchip:+ ($_xchip)}"; echo "folder=$_xfold"; echo "file=$_xfile"; echo "sha=$_xsum"; echo "started=$(date)"; } > "$DRVTEST_FILE"
    sync
    # The driver name the module registers, like r8152_oot
    _xname=$(module_name "$_xko")
    MODULE=$_xko DRIVER=${_xname:-${_xfile%.ko}} MODULE_SHA=$_xsum
    # If the adapter is eth0 now, make it eth0 again after the move
    _xswap=0
    [ "$(find_usb_nic)" = eth0 ] && _xswap=1
    run_detached "DRVTEST_FILE=\"$DRVTEST_FILE\"; DRVTEST_SWAP=$_xswap; drv_try" || { rm -f "$DRVTEST_FILE"; return 1; }
    # The TV app follows it through status --json instead
    [ "$NO_WAIT" = 1 ] && return 0
    _i=0
    while [ "$(drvtest_get state)" = running ] && [ "$_i" -lt 90 ]; do sleep 1; _i=$((_i + 1)); done
    if [ "$(drvtest_get state)" = running ]; then
        warn "Still testing in the background.  Run 'test-driver --last' in a minute for the result."
        return 0
    fi
    echo
    drvtest_show
}

# === Hook state ===
# enabled   the hook runs at boot (a symlink to this script, or a 2.0-2.2 copy)
# broken    the hook is a symlink to a script that's gone (an app was removed)
# legacy    a v1 hook, which renames eth0 even with no adapter
# legacy-disabled, disabled, none
hook_state() {
    if [ -L "$HOOK" ]; then
        if [ -r "$HOOK" ]; then echo enabled; else echo broken; fi
    elif [ -f "$HOOK" ]; then
        if grep -q "$MARKER" "$HOOK" 2>/dev/null; then echo enabled; else echo legacy; fi
    elif [ -f "$OLD_DISABLED_HOOK" ]; then
        echo legacy-disabled
    elif [ -e "$DISABLED_HOOK" ] || [ -L "$DISABLED_HOOK" ]; then
        echo disabled
    else
        echo none
    fi
}

# Stop the boot hook's background job (it only stays around with --watch, or
# while it is still waiting for the adapter). Checks the PID is really the hook.
stop_watcher() {
    # The Wi-Fi wake follower too, which can run without the hook's job
    stop_wake
    # Also one 2.11.16 or older started, which kept its PID in /tmp itself
    for _spf in "$PID_FILE" "$OLD_RUN_DIR/lg-usb-2-eth0.pid"; do
        [ -r "$_spf" ] || continue
        _pid=$(cat "$_spf" 2>/dev/null)
        case "$_pid" in ''|*[!0-9]*) rm -f "$_spf"; continue ;; esac
        if kill -0 "$_pid" 2>/dev/null && tr '\0' ' ' < "/proc/$_pid/cmdline" 2>/dev/null | grep -q 'S01fix-eth'; then
            kill "$_pid" 2>/dev/null && info "Stopped the hook's background job (PID $_pid)."
        fi
        rm -f "$_spf"
    done
}

# --wifi-wake's standby follower, started now rather than at the next boot,
# so turning it on works right away.  Stops one already running first.
start_wake() {
    stop_wake
    [ "$WIFI_WAKE" = 1 ] || return 0
    mkdir -p "$RUN_DIR" "${LOG_FILE%/*}" 2>/dev/null
    _wj="LOG_FILE=\"$LOG_FILE\"; RUN_DIR=\"$RUN_DIR\"; WAKE_MARK=\"$WAKE_MARK\"; WAKE_PID_FILE=\"$WAKE_PID_FILE\"
$CORE
wake_watch"
    if command -v setsid >/dev/null 2>&1; then
        setsid sh -c "$_wj" >> "$LOG_FILE" 2>&1 < /dev/null &
    else
        nohup sh -c "$_wj" >> "$LOG_FILE" 2>&1 < /dev/null &
    fi
    echo $! > "$WAKE_PID_FILE"
}

# Stop --wifi-wake's standby follower and its luna-send, checking each PID
stop_wake() {
    _owp="$OLD_RUN_DIR/lg-usb-2-eth0.wake.pid"
    for _wpf in "$WAKE_PID_FILE" "$WAKE_PID_FILE.keep" "$WAKE_PID_FILE.luna" "$_owp" "$_owp.keep" "$_owp.luna"; do
        _pid=$(cat "$_wpf" 2>/dev/null)
        rm -f "$_wpf"
        case "$_pid" in ''|*[!0-9]*) continue ;; esac
        if kill -0 "$_pid" 2>/dev/null && tr '\0' ' ' < "/proc/$_pid/cmdline" 2>/dev/null | grep -q 'S01fix-eth\|luna-send\|wake_watch'; then
            kill "$_pid" 2>/dev/null
        fi
    done
}

watcher_pid() {
    _pid=$(cat "$PID_FILE" 2>/dev/null)
    case "$_pid" in ''|*[!0-9]*) return 1 ;; esac
    kill -0 "$_pid" 2>/dev/null && echo "$_pid"
}

# A saved setting: from the settings file, or from a 2.0-2.2 hook that kept
# its settings inside itself
hook_setting() {
    for _f in "$CONF" "$HOOK" "$DISABLED_HOOK"; do
        if [ ! -f "$_f" ] || [ -L "$_f" ]; then continue; fi
        grep -q "^$1=" "$_f" 2>/dev/null || continue
        sed -n "s/^$1=\"\(.*\)\"$/\1/p" "$_f" 2>/dev/null | head -n 1
        return 0
    done
}

# Check settings before they're used as root, wherever they came from
settings_ok() {
    case "$WAIT_SECS" in ''|*[!0-9]*) return 1 ;; esac
    case "$WATCH" in 0|1) ;; *) return 1 ;; esac
    case "$WIFI_FALLBACK" in 0|1) ;; *) return 1 ;; esac
    case "$WIFI_WAKE" in 0|1) ;; *) return 1 ;; esac
    case "$BLOCK_UPDATES" in 0|1) ;; *) return 1 ;; esac
    case "$IPV6_OFF" in 0|1) ;; *) return 1 ;; esac
    case "$EEE_OFF" in 0|1) ;; *) return 1 ;; esac
    case "$HIDE_WIRED_TOAST" in 0|1) ;; *) return 1 ;; esac
    case "$BLOCK_RS" in 0|1) ;; *) return 1 ;; esac
    case "$BLOCK_PHONE" in 0|1) ;; *) return 1 ;; esac
    case "$STOP_DL" in 0|1) ;; *) return 1 ;; esac
    case "$REALTEK_MODE" in 0|1) ;; *) return 1 ;; esac
    case "$UI_LANG" in en|ru|es) ;; *) return 1 ;; esac
    case "$PARK_NAME" in eth[0-9]) ;; *) return 1 ;; esac
    case "$MODULE" in ''|/*.ko) ;; *) return 1 ;; esac
    case "$MODULE" in *[!A-Za-z0-9._/-]*) return 1 ;; esac
    case "$DRIVER" in *[!A-Za-z0-9_]*) return 1 ;; esac
    case "$MODULE_SHA" in *[!0-9a-f]*) return 1 ;; esac
    [ -z "$PIN_MAC" ] || echo "$PIN_MAC" | grep -Eq '^([0-9a-f]{2}:){5}[0-9a-f]{2}$' || return 1
    return 0
}

# Load saved settings into the variables, except ones given on the command line
load_settings() {
    if [ "$SET_MAC" = 0 ]; then PIN_MAC=$(hook_setting PIN_MAC); fi
    if [ "$SET_WAIT" = 0 ]; then _v=$(hook_setting WAIT_SECS); [ -n "$_v" ] && WAIT_SECS=$_v; fi
    if [ "$SET_MODULE" = 0 ]; then MODULE=$(hook_setting MODULE); DRIVER=$(hook_setting DRIVER); MODULE_SHA=$(hook_setting MODULE_SHA); fi
    if [ "$SET_WATCH" = 0 ]; then _v=$(hook_setting WATCH); [ -n "$_v" ] && WATCH=$_v; fi
    if [ "$SET_WIFI" = 0 ]; then _v=$(hook_setting WIFI_FALLBACK); [ -n "$_v" ] && WIFI_FALLBACK=$_v; fi
    if [ "$SET_WAKE" = 0 ]; then _v=$(hook_setting WIFI_WAKE); [ -n "$_v" ] && WIFI_WAKE=$_v; fi
    if [ "$SET_BLOCK" = 0 ]; then _v=$(hook_setting BLOCK_UPDATES); [ -n "$_v" ] && BLOCK_UPDATES=$_v; fi
    if [ "$SET_V6" = 0 ]; then _v=$(hook_setting IPV6_OFF); [ -n "$_v" ] && IPV6_OFF=$_v; fi
    if [ "$SET_EEE" = 0 ]; then _v=$(hook_setting EEE_OFF); [ -n "$_v" ] && EEE_OFF=$_v; fi
    if [ "$SET_HWT" = 0 ]; then _v=$(hook_setting HIDE_WIRED_TOAST); [ -n "$_v" ] && HIDE_WIRED_TOAST=$_v; fi
    if [ "$SET_RS" = 0 ]; then _v=$(hook_setting BLOCK_RS); [ -n "$_v" ] && BLOCK_RS=$_v; fi
    if [ "$SET_PHONE" = 0 ]; then _v=$(hook_setting BLOCK_PHONE); [ -n "$_v" ] && BLOCK_PHONE=$_v; fi
    if [ "$SET_GUARD" = 0 ]; then _v=$(hook_setting STOP_DL); [ -n "$_v" ] && STOP_DL=$_v; fi
    if [ "$SET_RTK" = 0 ]; then _v=$(hook_setting REALTEK_MODE); [ -n "$_v" ] && REALTEK_MODE=$_v; fi
    _v=$(hook_setting PARK_NAME); [ -n "$_v" ] && PARK_NAME=$_v
    _v=$(hook_setting UI_LANG); case "$_v" in en|ru|es) UI_LANG=$_v ;; esac
    _v=$(app_lang); [ -n "$_v" ] && UI_LANG=$_v
    return 0
}

# app_lang: the language the TV app runs in, when the app started this run
app_lang() { case "${LGU2E_APP_LANG:-}" in en|ru|es) echo "$LGU2E_APP_LANG" ;; esac; }

# One writer of $CONF at a time.  The app runs the script for its status
# every 30 seconds and for each action, and any run from the app can save its
# language, so two runs could write the settings at once through the same
# $CONF.new, and a G6's settings ended up as only UI_LANG (issue #26).
# A directory is the lock, with the holder's PID in it; one left by a run
# that's gone is taken over, and one held over 10 seconds is stale (a save
# takes milliseconds).
conf_lock() {
    _lk="$CONF.lock"
    _li=0
    mkdir -p "${CONF%/*}" 2>/dev/null
    while ! mkdir "$_lk" 2>/dev/null; do
        _lp=$(cat "$_lk/pid" 2>/dev/null)
        if [ -n "$_lp" ] && ! kill -0 "$_lp" 2>/dev/null; then rm -rf "$_lk"; continue; fi
        _li=$((_li + 1))
        if [ "$_li" -ge 50 ]; then rm -rf "$_lk"; continue; fi
        sleep 0.2 2>/dev/null || sleep 1
    done
    echo $$ > "$_lk/pid"
}
conf_unlock() { rm -rf "$CONF.lock"; }

# When the app's language changed since the hook was set up, save the new one,
# so the next boot's messages are in it too.  Only for runs from the app, and
# only the one setting: written to a file of this run's own and swapped in
# whole, only when every other line made it.
app_lang_sync() {
    _al=$(app_lang)
    [ -n "$_al" ] && [ -f "$CONF" ] && [ ! -L "$CONF" ] || return 0
    [ "$(hook_setting UI_LANG)" != "$_al" ] || return 0
    conf_lock
    # Again under the lock: another run may have just saved it, or removed it
    if [ -f "$CONF" ] && [ ! -L "$CONF" ] && [ "$(hook_setting UI_LANG)" != "$_al" ]; then
        _ct="$CONF.new.$$"
        if grep -q '^UI_LANG=' "$CONF"; then
            sed "s/^UI_LANG=.*/UI_LANG=\"$_al\"/" "$CONF" > "$_ct"
        else
            { cat "$CONF"; echo "UI_LANG=\"$_al\""; } > "$_ct"
        fi
        if [ "$(grep -c '^UI_LANG=' "$_ct" 2>/dev/null)" = 1 ] && \
            [ "$(grep -vc '^UI_LANG=' "$_ct" 2>/dev/null)" = "$(grep -vc '^UI_LANG=' "$CONF" 2>/dev/null)" ]; then
            mv -f "$_ct" "$CONF"
        fi
        rm -f "$_ct"
    fi
    conf_unlock
    return 0
}

# webOS 26 (webOS 11) no longer puts homebrew apps in the "public" group, so
# this app can't reach the Homebrew Channel's root service and says it can't
# reach the TV as root, even on a rooted TV (issue #32).  `app-access`, run
# by the user over SSH, puts this app (and only this app) in
# org.webosbrew.hbchannel.service.group, which the Homebrew Channel's own app
# has, and has the Luna bus reread its permissions.  It never runs on its own,
# not even from the boot hook: it's the user's choice.  Nothing belonging to
# the Homebrew Channel or other apps is changed, so the Homebrew Channel's own
# updates are unaffected.  Only a file in the one-line layout webOS writes is
# changed.
HBC_GROUP="org.webosbrew.hbchannel.service.group"
HBC_SVC="org.webosbrew.hbchannel.service"
# 2.11.28 also added a permissions file to the Homebrew Channel itself.  That
# was the wrong call: this script leaves other people's apps alone.
# `app-access` takes it back out where it's provably ours: the exact file
# 2.11.28 wrote, listed first in the manifest the way 2.11.28 put it, on a
# Homebrew Channel 0.7.3 or older (0.8.0 makes the same file itself, so it's
# never touched there).
# With "check", only says whether it's there.
hbc_undo_backport() {
    _ld="${LGU2E_ROOT}/var/luna-service2-dev"
    _mf="$_ld/manifests.d/org.webosbrew.hbchannel.json"
    _af="$_ld/api-permissions.d/$HBC_SVC.api.lunabus.query.json"
    [ -f "$_af" ] && [ ! -L "$_af" ] || return 1
    [ "$(cat "$_af" 2>/dev/null)" = "{\"lunabus.query\":[\"$HBC_SVC/*\"]}" ] || return 1
    [ -f "$_mf" ] && [ ! -L "$_mf" ] && [ -w "$_mf" ] || return 1
    _mc=$(cat "$_mf" 2>/dev/null)
    case "$_mc" in *'"version":"0.'[0-6].*|*'"version":"0.7.'[0-3]'"'*) ;; *) return 1 ;; esac
    case "$_mc" in *"\"apiPermissionFiles\":[\"$_af\","*) ;; *) return 1 ;; esac
    [ "$1" = check ] && return 0
    _mt="$_mf.new.$$"
    # Without a newline at the end, as the Homebrew Channel writes it
    if ! { printf '%s' "$_mc" | sed "s|\"apiPermissionFiles\":\[\"$_af\",|\"apiPermissionFiles\":[|" > "$_mt" && ! grep -q "$_af" "$_mt" && mv -f "$_mt" "$_mf"; }; then
        rm -f "$_mt"
        return 1
    fi
    rm -f "$_af"
    return 0
}
app_group() {
    _pf="${LGU2E_ROOT}/var/luna-service2-dev/client-permissions.d/$APP_ID.app.json"
    [ -f "$_pf" ] && [ ! -L "$_pf" ] && [ -w "$_pf" ] || return 1
    _pc=$(tr -d ' \t\r\n' < "$_pf" 2>/dev/null)
    case "$_pc" in *"\"$HBC_GROUP\""*) return 1 ;; esac
    case "$_pc" in "{\"$APP_ID-*\":[\""*"\"]}") ;; *) return 1 ;; esac
    _pi=${_pc#*:\[}
    case "${_pi%\]\}}" in *[][{}:]*) return 1 ;; esac
    _pt="$_pf.new.$$"
    if ! { printf '%s\n' "${_pc%]\}},\"$HBC_GROUP\"]}" > "$_pt" && mv -f "$_pt" "$_pf"; }; then
        rm -f "$_pt"
        return 1
    fi
    return 0
}
app_access() {
    [ -n "$LGU2E_ROOT" ] || [ "$(id -u)" = 0 ] || error_exit "Run this as root on the TV (it needs a rooted TV)."
    _hc=0
    if hbc_undo_backport; then
        _hc=1
        log "$GREEN" "Took back out the permissions file 2.11.28 added to the Homebrew Channel."
    fi
    _pf="${LGU2E_ROOT}/var/luna-service2-dev/client-permissions.d/$APP_ID.app.json"
    if app_group; then
        _hc=1
        log "$GREEN" "The TV app can reach the Homebrew Channel now.  Reopen the app."
    elif [ ! -f "$_pf" ]; then
        log "$YELLOW" "The TV app isn't installed, so there's nothing to change."
    elif grep -q "$HBC_GROUP" "$_pf" 2>/dev/null; then
        log "$GREEN" "The TV app already has access to the Homebrew Channel."
    else
        log "$YELLOW" "The TV app's permissions file isn't in the layout this script knows, so it was left alone."
    fi
    if [ "$_hc" = 1 ] && command -v ls-control > /dev/null 2>&1; then
        ls-control scan-services > /dev/null 2>&1
    fi
    return 0
}

# Absolute path of this script
self_path() {
    case "$0" in /*) _sp=$0 ;; *) _sp="$(pwd)/$0" ;; esac
    readlink -f "$_sp" 2>/dev/null || echo "$_sp"
}

# What the boot hook links to. Inside the TV app, the app's own copy. Otherwise
# a copy in /home/root/lg-usb-2-eth0, so the hook doesn't point at /tmp.
hook_target() {
    _self=$(self_path)
    case "$_self" in
        */usr/palm/applications/*)
            # run-parts skips files that aren't executable. If the app's copy
            # can't be made executable, fall back to a copy in /home/root.
            [ -x "$_self" ] || chmod 755 "$_self" 2>/dev/null
            if [ -x "$_self" ]; then echo "$_self"; return 0; fi ;;
    esac
    _dst="$SCRIPT_HOME/LG-USB-2-ETH0.sh"
    if [ "$_self" != "$(readlink -f "$_dst" 2>/dev/null)" ]; then
        mkdir -p "$SCRIPT_HOME" || return 1
        { cp -f "$_self" "$_dst.new" && chmod 755 "$_dst.new" && mv -f "$_dst.new" "$_dst"; } || return 1
    fi
    echo "$_dst"
}

# Save the settings, then point the boot hook at this script. The Homebrew
# Channel's rules want startup scripts symlinked, not copied, so an updated
# script (or app) is picked up without reinstalling the hook.
write_hook() {
    mkdir -p "$INIT_DIR" "${CONF%/*}" || error_exit "Could not create $INIT_DIR."
    conf_lock
    _ct="$CONF.new.$$"
    {
        echo "# $MARKER v$VERSION. Change it with: sh LG-USB-2-ETH0.sh install [options]"
        echo "PIN_MAC=\"$PIN_MAC\""
        echo "WAIT_SECS=\"$WAIT_SECS\""
        echo "PARK_NAME=\"$PARK_NAME\""
        echo "MODULE=\"$MODULE\""
        echo "DRIVER=\"$DRIVER\""
        echo "MODULE_SHA=\"$MODULE_SHA\""
        echo "WATCH=\"$WATCH\""
        echo "WIFI_FALLBACK=\"$WIFI_FALLBACK\""
        echo "WIFI_WAKE=\"$WIFI_WAKE\""
        echo "BLOCK_UPDATES=\"$BLOCK_UPDATES\""
        echo "IPV6_OFF=\"$IPV6_OFF\""
        echo "EEE_OFF=\"$EEE_OFF\""
        echo "HIDE_WIRED_TOAST=\"$HIDE_WIRED_TOAST\""
        echo "BLOCK_RS=\"$BLOCK_RS\""
        echo "BLOCK_PHONE=\"$BLOCK_PHONE\""
        echo "STOP_DL=\"$STOP_DL\""
        echo "REALTEK_MODE=\"$REALTEK_MODE\""
        echo "UI_LANG=\"$UI_LANG\""
        echo "KERNEL=\"$(uname -r | tr -cd 'A-Za-z0-9._+-')\""
    } > "$_ct" || { rm -f "$_ct"; conf_unlock; error_exit "Could not write $CONF."; }
    mv -f "$_ct" "$CONF" || { rm -f "$_ct"; conf_unlock; error_exit "Could not write $CONF."; }
    conf_unlock
    _target=$(hook_target) || error_exit "Could not put a copy of the script in $SCRIPT_HOME."
    { ln -sfn "$_target" "$HOOK.new" && mv -f "$HOOK.new" "$HOOK"; } || error_exit "Could not install $HOOK."
    rm -f "$DISABLED_HOOK" "$OLD_DISABLED_HOOK"
}

# Run by the Homebrew Channel at boot, through the S01fix-eth symlink. Starts
# the background job and returns at once. Does nothing without valid settings.
boot_main() {
    PATH=$PATH:/usr/sbin:/usr/bin:/sbin:/bin
    [ -f "$CONF" ] || exit 0
    load_settings
    mkdir -p "$RUN_DIR" "${LOG_FILE%/*}" 2>/dev/null
    if ! settings_ok; then
        echo "=== $(date) boot hook: $CONF has invalid settings, so nothing was changed ===" >> "$LOG_FILE"
        exit 0
    fi
    # Keep the log small
    [ -f "$LOG_FILE" ] && [ "$(wc -c < "$LOG_FILE")" -gt 32768 ] && mv -f "$LOG_FILE" "$LOG_FILE.1"
    # One background job at a time: one that 'install' started stops here
    _opid=$(watcher_pid) && tr '\0' ' ' < "/proc/$_opid/cmdline" 2>/dev/null | grep -q 'S01fix-eth' && kill "$_opid" 2>/dev/null
    case "${LGU2E_WATCH_ONLY:-}" in
        full|light) ( watch_restart "$LGU2E_WATCH_ONLY" ) >> "$LOG_FILE" 2>&1 < /dev/null & ;;
        *) ( boot_run ) >> "$LOG_FILE" 2>&1 < /dev/null & ;;
    esac
    echo $! > "$PID_FILE"
    exit 0
}

# The background job again, after 'install' stopped it to save new settings,
# without the boot's swap.  "full": one was running, so it carries on as it
# was.  "light": none was, so only what can't wait for a boot (the update
# block's check, IPv6 off, EEE off, the connection history): following the
# adapter, moving it to a driver and the Wi-Fi backup start at the next boot,
# as they always have.
watch_restart() {
    echo "=== $(date) background job started again with the new settings ==="
    if [ "$1" = light ]; then WATCH=0; DRIVER=""; WIFI_FALLBACK=0; fi
    if [ "$WATCH" = 1 ] || [ -n "$DRIVER" ] || [ "$WIFI_FALLBACK" = 1 ] || [ "$IPV6_OFF" = 1 ] || [ "$BLOCK_UPDATES" = 1 ] || [ "$BLOCK_RS" = 1 ] || [ "$EEE_OFF" = 1 ]; then
        watch_run
    fi
    return 0
}

# Start the background job now, after a settings change ('install'), when the
# hook is on and a setting needs it.  WHICH is full or light, as above.
start_watcher() {
    [ "$(hook_state)" = enabled ] && [ -L "$HOOK" ] || return 0
    [ "$WATCH" = 1 ] || [ -n "$DRIVER" ] || [ "$WIFI_FALLBACK" = 1 ] || [ "$IPV6_OFF" = 1 ] || [ "$BLOCK_UPDATES" = 1 ] || [ "$BLOCK_RS" = 1 ] || [ "$EEE_OFF" = 1 ] || return 0
    if command -v setsid >/dev/null 2>&1; then
        LGU2E_WATCH_ONLY=$1 setsid sh "$HOOK" < /dev/null > /dev/null 2>&1
    else
        LGU2E_WATCH_ONLY=$1 sh "$HOOK" < /dev/null > /dev/null 2>&1
    fi
    return 0
}

# === Live changes ===
# Interface the current SSH session comes in on, if we can tell
session_iface() {
    _ip=$(echo "$SSH_CONNECTION" | awk '{print $3}')
    [ -n "$_ip" ] || return 0
    ip -o -4 addr show 2>/dev/null | awk -v ip="$_ip" '{split($4, a, "/"); if (a[1] == ip) {print $2; exit}}'
}

# Renaming takes interfaces down, which drops a session that uses them. So the
# change runs detached from this session and finishes even if we get cut off.
run_detached() {
    _what=$1
    _sess=$(session_iface)
    _usb=$(find_usb_nic)
    _bi=$(find_builtin_nic)
    if [ -n "$_sess" ] && { [ "$_sess" = "$_usb" ] || [ "$_sess" = "$_bi" ]; }; then
        warn "You're connected through $_sess, which is about to be renamed."
        echo "Your session will drop for a moment. The change still finishes on the TV."
        echo "Reconnect over Wi-Fi (or the other cable) afterwards. Its IP address may change."
        confirm "Go ahead?" || { echo "Cancelled. Nothing changed."; return 1; }
    elif [ -z "$SSH_CONNECTION" ]; then
        warn "If you're connected over a wired port, this drops your session for a moment."
        echo "The change still finishes on the TV. Wi-Fi is the safe way in."
        confirm "Go ahead?" || { echo "Cancelled. Nothing changed."; return 1; }
    fi
    # The pinned usbnet.ko for this kernel, if it has one: the job can't
    # read the driver tables
    _ujr=$(usbnet_row "$(uname -r)") || _ujr=""
    case "$_ujr" in *[!A-Za-z0-9:/._\ -]*) _ujr="" ;; esac
    _job="PIN_MAC=\"$PIN_MAC\"; PARK_NAME=\"$PARK_NAME\"; MODULE=\"$MODULE\"; DRIVER=\"$DRIVER\"; MODULE_SHA=\"$MODULE_SHA\"; REALTEK_MODE=\"$REALTEK_MODE\"; USBNET_ROW=\"$_ujr\"
LOG_FILE=\"$LOG_FILE\"; RUN_DIR=\"$RUN_DIR\"
$CORE
$_what"
    _now="$RUN_DIR/lg-usb-2-eth0.now"
    mkdir -p "$RUN_DIR" "${LOG_FILE%/*}" 2>/dev/null
    : > "$_now"
    if command -v setsid >/dev/null 2>&1; then
        setsid sh -c "$_job" > "$_now" 2>&1 < /dev/null &
    else
        nohup sh -c "$_job" > "$_now" 2>&1 < /dev/null &
    fi
    _pid=$!
    _i=0
    while kill -0 "$_pid" 2>/dev/null && [ "$_i" -lt 20 ]; do
        sleep 1
        _i=$((_i + 1))
    done
    cat "$_now" 2>/dev/null
    if kill -0 "$_pid" 2>/dev/null; then
        warn "Still working in the background. Run 'status' in a minute to see how it went."
    fi
    { echo "=== $(date) $_what (by hand) ==="; cat "$_now"; } >> "$LOG_FILE" 2>/dev/null
    return 0
}

# === Commands ===
show_plan() {
    _usb=$(find_usb_nic)
    _bi=$(find_builtin_nic)
    echo
    print_tv
    echo "Built-in:  ${_bi:-not found}"
    if [ -n "$_usb" ]; then
        echo "Adapter:   $_usb, driver $(nic_driver "$_usb"), MAC $(nic_mac "$_usb")"
    else
        echo "Adapter:   none visible${PIN_MAC:+ with MAC $PIN_MAC} (unplugged, or no driver for it)"
    fi
    echo
}

install_fix() {
    preflight
    hbc_present || error_exit "Homebrew Channel not found. It runs the boot hook, so install it first."
    load_settings
    settings_ok || error_exit "The saved settings in $CONF aren't valid. Run 'uninstall', then 'install' again."
    resolve_driver
    show_plan
    info "At every boot the hook will:"
    echo "  1. Wait up to ${WAIT_SECS}s in the background for a USB Ethernet adapter${PIN_MAC:+ with MAC $PIN_MAC}"
    [ -n "$MODULE" ] && echo "     (after loading $MODULE, and moving the adapter from cdc_ncm to $DRIVER)"
    [ -z "$MODULE" ] && [ "$REALTEK_MODE" = 1 ] && [ -d "$USB_DRIVERS/r8152" ] && echo "     (switching a Realtek adapter left on the generic driver to its Realtek mode, so the kernel's own r8152 takes it)"
    echo "  2. If one shows up, rename the built-in port to $PARK_NAME and the adapter to eth0"
    echo "  3. If none shows up, change nothing, so the built-in port keeps working"
    [ "$WATCH" = 1 ] && echo "  4. Keep watching: swap the adapter in when it's plugged in, give eth0 back when it's unplugged"
    [ "$WIFI_FALLBACK" = 1 ] && echo "  -  If eth0 loses its cable link for ${WIFI_GRACE}s while Wi-Fi is off, turn Wi-Fi on, and off again once the cable works"
    [ "$WIFI_WAKE" = 1 ] && echo "  -  Before standby, disconnect only the adapter's network session so Wi-Fi stays ready for Wake on LAN, and connect it again on wake"
    [ "$BLOCK_UPDATES" = 1 ] && echo "  -  Block firmware updates more thoroughly, on top of the Homebrew Channel's own block (starts now)"
    [ "$BLOCK_UPDATES" = 1 ] && [ "$BLOCK_PHONE" = 1 ] && echo "  -  Stop phone apps (LG ThinQ) starting a firmware update (from the next TV start)"
    [ "$BLOCK_UPDATES" = 1 ] && [ "$STOP_DL" = 1 ] && echo "  -  Stop a firmware download that starts anyway"
    [ "$BLOCK_RS" = 1 ] && echo "  -  Block LG Remote Support, so LG can't push an update during a support session (starts now; LG support can't connect while it's on)"
    [ "$IPV6_OFF" = 1 ] && echo "  -  Turn IPv6 off and keep it off, so connections don't wait for a broken IPv6 (starts now)"
    [ "$EEE_OFF" = 1 ] && echo "  -  Turn Energy Efficient Ethernet off on the adapter, whenever its link comes up (starts now)"
    [ "$HIDE_WIRED_TOAST" = 1 ] && echo "  -  Hide webOS's \"Wired Connection\" toast when the adapter comes up as eth0, at every boot (and on reconnects)"
    echo "It writes $CONF and the link $HOOK, and nothing else."
    case "$(hook_state)" in legacy|legacy-disabled)
        warn "This replaces the v1 hook, which renamed eth0 even with no adapter plugged in." ;;
    esac
    [ -z "$(find_usb_nic)" ] && warn "No adapter is visible right now. Run 'status' if it's plugged in."
    if [ -n "$MODULE" ] && { [ -e "$AUTOBIND_HOOK" ] || [ -L "$AUTOBIND_HOOK" ]; }; then
        warn "DonZoomik's r8152-autobind boot hook is installed too ($AUTOBIND_HOOK)."
        echo "  It does the same job as --module. Keep only one: sh /home/root/r8152-autobind.sh uninstall"
    fi
    confirm "Install the boot hook?" || { echo "Cancelled. Nothing changed."; return 1; }
    _had_job=""
    watcher_pid > /dev/null && _had_job=1
    stop_watcher
    write_hook
    success "Boot hook installed: $HOOK"
    [ -f "$WAKE_MARK" ] && wake_restore 1
    # Wi-Fi wake follows standby from now on, not only after the next boot
    if [ "$WIFI_WAKE" = 1 ]; then
        start_wake
        success "Wi-Fi wake in standby is on now, no restart needed."
    fi
    if [ "$BLOCK_UPDATES" = 1 ]; then
        updates_block
    elif [ -f "$UPD_MARK" ] || [ -f "$UPD_AUTO_MARK" ] || [ -f "$SSG_MARK" ] || grep -q "$UPD_TAG" "$HOSTS_FILE" 2>/dev/null; then
        updates_unblock
        echo "Update blocking is off again.  The Homebrew Channel's own block is unchanged."
    fi
    if [ "$BLOCK_RS" = 1 ]; then
        rs_block
    elif grep -q "$RS_TAG" "$HOSTS_FILE" 2>/dev/null || rs_any_rule; then
        rs_unblock
        echo "LG Remote Support isn't blocked anymore."
    fi
    if [ "$EEE_OFF" = 1 ]; then
        if eee_tool > /dev/null; then
            eee_off
        else
            warn "--eee-off needs ethtool, and this TV doesn't have it.  With Entware: opkg install ethtool.  It's saved, and starts working once ethtool is there."
        fi
    fi
    if [ "$IPV6_OFF" = 1 ]; then
        ipv6_off
        success "IPv6 is off now."
    elif [ -f "$IPV6_MARK" ]; then
        ipv6_restore
        echo "IPv6 is back to how it was."
    fi
    if [ "$APPLY_NOW" = 1 ]; then
        rm -f "$TAKEOVER_STATE"
        run_detached "realtek_mode; wait_for_nic; swap_in"
    else
        echo "It takes effect at the next reboot. Run 'apply' to switch now."
    fi
    # The background job again, so the update block's check and the rest
    # don't wait for a boot (these TVs can go weeks in standby without one).
    # Light while a swap from --now is running, so the two never race.
    if [ -n "$_had_job" ] && [ "$APPLY_NOW" != 1 ]; then start_watcher full; else start_watcher light; fi
}

# Put back everything the options changed on the TV.  Used by uninstall and
# when the app is removed.
undo_changes() {
    [ -f "$WAKE_MARK" ] && { wake_restore 1 || rm -f "$WAKE_MARK"; }
    if [ -f "$WIFI_MARK" ]; then
        rm -f "$WIFI_MARK"
        warn "The Wi-Fi fallback had turned Wi-Fi on, and it stays on.  Turn it off in the TV's network settings if you don't want it."
    fi
    _ucf=0
    if [ -f "$UPD_MARK" ] || [ -f "$UPD_AUTO_MARK" ] || [ -f "$SSG_MARK" ] || grep -q "$UPD_TAG" "$HOSTS_FILE" 2>/dev/null || { fw_usable && upd_fw_rule; }; then
        if updates_unblock; then
            echo "Undid --block-updates.  The Homebrew Channel's own Block system updates is unchanged."
        else
            _ucf=1
        fi
    fi
    if grep -q "$RS_TAG" "$HOSTS_FILE" 2>/dev/null || rs_any_rule; then
        rs_unblock
        echo "Undid --block-remote-support."
    fi
    if [ -f "$IPV6_MARK" ]; then
        ipv6_restore
        echo "Undid --ipv6-off: IPv6 is back to how it was."
    fi
    arp_restore
    return "$_ucf"
}
# Remove every file the script keeps: history, counts, the log, downloaded
# drivers and its own copy.  Nothing of it is left on the TV.
purge_data() {
    # Not the saved update settings: updates_unblock removes those once
    # they're back, and keeps them to try again when they aren't
    rm -f "$SPEED_HIST" "$SPEED_CHOICE" "$UPD_STATS" "$UPD_HITS" "$LINK_LOG" "$DRVTEST_FILE" \
        "$LOG_FILE.1" 2>/dev/null
    rm -rf "$DRIVER_DIR" 2>/dev/null
    rm -f "$SCRIPT_HOME/LG-USB-2-ETH0.sh" "$SCRIPT_HOME/LG-USB-2-ETH0.sh.new" 2>/dev/null
    rmdir "$SCRIPT_HOME" 2>/dev/null
    # The run folder too, but not the job's own PID file while it runs
    for _pf in "$RUN_DIR"/*; do
        [ -e "$_pf" ] || continue
        case "$_pf" in "$PID_FILE") continue ;; esac
        rm -rf "$_pf"
    done
    rm -f "$LOG_FILE"
    return 0
}
uninstall_fix() {
    preflight
    if [ "$(hook_state)" = none ]; then
        conf_lock; rm -f "$CONF"; conf_unlock
        info "No boot hook installed."
    else
        confirm "Remove the boot hook?" || { echo "Cancelled. Nothing changed."; return 1; }
        stop_watcher
        conf_lock
        rm -f "$HOOK" "$DISABLED_HOOK" "$OLD_DISABLED_HOOK" "$HOOK.new" "$CONF" || { conf_unlock; error_exit "Could not remove the hook."; }
        conf_unlock
        success "Boot hook removed."
    fi
    undo_changes || warn "Not everything could be put back.  Run uninstall again in a minute to try again."
    purge_data
    _bi=$(find_builtin_nic)
    if [ "$APPLY_NOW" = 1 ]; then
        run_detached swap_out
    elif [ -n "$_bi" ] && [ "$_bi" != eth0 ]; then
        echo "The adapter stays eth0 until you reboot or run 'revert'."
    fi
}

disable_fix() {
    case "$(hook_state)" in
        enabled|legacy|broken)
            stop_watcher
            { { [ -L "$HOOK" ] || chmod 644 "$HOOK"; } && mv -f "$HOOK" "$DISABLED_HOOK"; } || error_exit "Could not disable the hook."
            success "Hook disabled. It won't run at boot until you enable it." ;;
        legacy-disabled)
            { chmod 644 "$OLD_DISABLED_HOOK" && mv -f "$OLD_DISABLED_HOOK" "$DISABLED_HOOK"; } || error_exit "Could not move the old hook."
            success "Moved the v1 disabled hook out of init.d, where it could still run at boot." ;;
        disabled) info "The hook is already disabled." ;;
        *) warn "No boot hook installed." ;;
    esac
}

enable_fix() {
    _from=""
    case "$(hook_state)" in
        disabled) _from=$DISABLED_HOOK ;;
        legacy-disabled) _from=$OLD_DISABLED_HOOK ;;
        enabled|legacy|broken) info "The hook is already enabled."; return 0 ;;
        *) warn "No boot hook installed. Use 'install'."; return 0 ;;
    esac
    { mv -f "$_from" "$HOOK" && { [ -L "$HOOK" ] || chmod 755 "$HOOK"; }; } || error_exit "Could not enable the hook."
    success "Hook enabled. It runs at the next boot."
    [ -L "$HOOK" ] || grep -q "$MARKER" "$HOOK" || warn "This is the v1 hook. Run 'install' to upgrade it."
}

apply_now() {
    preflight
    use_hook_driver
    if [ -n "$DRIVER" ]; then
        rm -f "$TAKEOVER_STATE"
        run_detached "load_module; take_over; wait_for_nic; swap_in && adapter_first"
    elif [ "$REALTEK_MODE" = 1 ]; then
        rm -f "$TAKEOVER_STATE"
        run_detached "realtek_mode; wait_for_nic; swap_in && adapter_first"
    else
        run_detached "swap_in && adapter_first"
    fi
}
revert_now() { preflight; run_detached swap_out; }

# Known USB Ethernet chips (vendor:product), to spot an adapter with no driver
known_nic_id() {
    case "$1" in
        0bda:8152) echo "Realtek RTL8152" ;;
        0bda:8153) echo "Realtek RTL8153" ;;
        0bda:8156) echo "Realtek RTL8156" ;;
        0bda:8157) echo "Realtek RTL8157" ;;
        0bda:8050|0bda:8052|0bda:8053|0bda:8151|0bda:8155|0bda:815a) echo "Realtek RTL815x" ;;
        0b95:1790|0b95:178a) echo "ASIX AX88179/178A" ;;
        0b95:1780) echo "ASIX AX88178" ;;
        0b95:7720|0b95:772a|0b95:772b|0b95:7e2b|0b95:1720|05ac:1402) echo "ASIX AX88772/88172" ;;
        0424:7500|0424:7505|0424:9500|0424:ec00) echo "Microchip/SMSC" ;;
        0424:7800|0424:7801|0424:7850|07c9:0012) echo "Microchip LAN78xx" ;;
        2eca:c101|0b95:2790|0b95:2791|1c04:0015|20f4:e05a) echo "Aquantia AQC111/112" ;;
        0a46:9601|0a46:6688|0a46:0268|0a46:8515|0a46:9000|0fe6:8101|0fe6:9700|07aa:9601|0a47:9601) echo "Davicom DM9601" ;;
        2357:0601|2357:0602) echo "TP-Link (Realtek)" ;;
        045e:07ab|045e:07c6|045e:0927|13b1:0041|0b05:1976|17ef:3052|17ef:3054|17ef:3069|17ef:3082|17ef:720c|17ef:7214|17ef:721e|17ef:a387|04e8:a101|0955:09ff) echo "OEM Realtek" ;;
        *) return 1 ;;
    esac
}

speed_label() {
    case "$1" in
        1.5|12) echo "USB 1.1" ;;
        480) echo "USB 2.0" ;;
        5000) echo "USB 3.0" ;;
        10000|20000) echo "USB 3.1+" ;;
        *) echo "USB ${1:-?}" ;;
    esac
}

show_status() {
    ISSUES=0
    ISSUE_LIST=""
    NOTES=""
    echo
    log "$CYAN" "=== LG-USB-2-ETH0 v$VERSION status ==="
    print_tv

    echo
    log "$CYAN" "Boot hook"
    case "$(hook_state)" in
        enabled)
            if [ -L "$HOOK" ]; then
                log "$GREEN" "  Installed and enabled ($HOOK -> $(readlink "$HOOK"))"
            else
                log "$GREEN" "  Installed and enabled ($HOOK)"
                status_note "The hook is a copy from an older version. Run 'install' to switch it to a link (your settings are kept)."
            fi
            _s="  Waits $(hook_setting WAIT_SECS)s"
            [ -n "$(hook_setting PIN_MAC)" ] && _s="$_s, only for MAC $(hook_setting PIN_MAC)"
            [ -n "$(hook_setting MODULE)" ] && _s="$_s, loads $(hook_setting MODULE)"
            [ -n "$(hook_setting DRIVER)" ] && _s="$_s (driver $(hook_setting DRIVER))"
            [ "$(hook_setting WATCH)" = 1 ] && _s="$_s, keeps watching (--watch)"
            [ "$(hook_setting WIFI_FALLBACK)" = 1 ] && _s="$_s, Wi-Fi as a backup (--wifi-fallback)"
            [ "$(hook_setting WIFI_WAKE)" = 1 ] && _s="$_s, Wi-Fi wake in standby (--wifi-wake)"
            [ "$(hook_setting BLOCK_UPDATES)" = 1 ] && _s="$_s, blocks firmware updates (--block-updates)"
            [ "$(hook_setting BLOCK_UPDATES)" = 1 ] && [ "$(hook_setting BLOCK_PHONE)" = 0 ] && _s="$_s, but not from phone apps (--no-block-phone-updates)"
            [ "$(hook_setting BLOCK_UPDATES)" = 1 ] && [ "$(hook_setting STOP_DL)" = 0 ] && _s="$_s, doesn't stop downloads (--no-stop-downloads)"
            [ "$(hook_setting IPV6_OFF)" = 1 ] && _s="$_s, IPv6 off (--ipv6-off)"
            [ "$(hook_setting EEE_OFF)" = 1 ] && _s="$_s, EEE off (--eee-off)"
            [ "$(hook_setting HIDE_WIRED_TOAST)" = 1 ] && _s="$_s, hides the wired-connection toast (--hide-wired-toast)"
            [ "$(hook_setting BLOCK_RS)" = 1 ] && _s="$_s, blocks LG Remote Support (--block-remote-support)"
            echo "$_s"
            _w=$(watcher_pid) && echo "  Background job running (PID $_w)" ;;
        legacy)
            log "$YELLOW" "  Old v1 hook installed. It renames eth0 even with no adapter plugged in."
            status_issue "Run 'install' to replace the v1 hook." ;;
        legacy-disabled)
            log "$YELLOW" "  Old v1 hook, \"disabled\" inside init.d ($OLD_DISABLED_HOOK)"
            status_issue "Busybox run-parts may still run that file at boot. Run 'disable' to move it out, or 'install' to upgrade." ;;
        disabled) log "$YELLOW" "  Installed but disabled ($DISABLED_HOOK)" ;;
        broken)
            log "$YELLOW" "  The hook points at a script that's gone ($(readlink "$HOOK"))"
            status_issue "The app or script the boot hook used was removed. Run 'install' to relink it, or 'uninstall'." ;;
        none) echo "  Not installed" ;;
    esac
    hbc_present || status_issue "Homebrew Channel not found, so a boot hook would never run."

    echo
    log "$CYAN" "Network interfaces"
    _usb_seen=0
    _wired_up=0
    for _sp in "$NET"/*; do
        _sn=${_sp##*/}
        [ -e "$_sp/device" ] || is_builtin_nic "$_sn" || continue
        if is_wifi "$_sn"; then _kind="Wi-Fi"
        elif is_usb_nic "$_sn"; then _kind="USB Ethernet"; _usb_seen=1
        elif is_builtin_nic "$_sn"; then _kind="built-in Ethernet"
        else _kind="other"
        fi
        _car=$(sysval "$_sp/carrier" 2>/dev/null)
        _spd=$(sysval "$_sp/speed" 2>/dev/null)
        case "$_spd" in ''|-1|*[!0-9]*) _spd="" ;; esac
        [ "$_car" = 1 ] && [ "$_kind" != "Wi-Fi" ] && _wired_up=$((_wired_up + 1))
        _sd=$(nic_driver "$_sn")
        [ -n "$_sd" ] || [ -e "$_sp/device" ] || _sd=virtual
        printf '  %-9s %-18s driver %-14s %s\n' "$_sn" "$_kind" "$_sd" "$(nic_mac "$_sn")"
        if [ "$_kind" = "Wi-Fi" ]; then
            if [ "$_car" = 1 ]; then _line="connected"; else _line="not connected"; fi
        elif [ "$_car" = 1 ]; then _line="cable in"
        else _line="no cable"
        fi
        [ -n "$_spd" ] && _line="$_line, link $_spd Mbit/s"
        _ip=$(iface_ipv4 "$_sn")
        _line="$_line, IPv4 ${_ip:-none}"
        if [ "$_kind" = "USB Ethernet" ]; then
            _bus=$(sysval "$_sp/device/../speed")
            _line="$_line, on $(speed_label "$_bus")"
            [ "$_bus" = 12 ] && status_issue "$_sn runs at USB 1.1 speed. Try another port or cable."
            case "$_ip" in 169.254.*) status_issue "$_sn has no address from your router: ${_ip%/*} is one the TV gives itself when the router doesn't answer. Unplug and replug the network cable, or restart the router." ;; esac
            if [ "$_bus" = 480 ]; then
                status_note "$_sn is on USB 2.0, which tops out around 300 Mbit/s on these TVs."
                has_usb3 && status_note "If this TV has a blue USB 3.0 port, the adapter can go faster plugged straight into it, or through a USB 3.0 cable or converter.  Many LG TVs only have USB 2.0 ports."
            fi
            [ "$_car" = 1 ] && [ -z "$_ip" ] && status_note "$_sn has a cable but no IPv4 address yet. webOS may still be setting it up."
            _dup=$(nic_duplex "$_sn")
            [ "$_dup" = half ] && _line="$_line, half duplex"
            if [ "$_car" = 1 ] && [ -n "$_spd" ] && [ "$_spd" -lt 1000 ]; then
                status_issue "$_sn's cable link is only $_spd Mbit/s, so it's no faster than the built-in port. Usually that's a cable with only two wire pairs (many flat or old cables), a 100 Mbit/s port on the router or switch, or a loose plug. Try a Cat5e or better cable, or another port."
            elif [ "$_car" = 1 ] && [ "$_dup" = half ]; then
                status_issue "$_sn's cable link is half duplex, which is slow and loses packets. Try another cable or another port on the router or switch."
            fi
        fi
        echo "            $_line"
    done
    _def=$(def_iface)
    echo "  Default route: ${_def:-none}"

    # USB adapters the kernel sees but no network driver claimed
    for _u in "$USB_DEVS"/*; do
        [ -r "$_u/idVendor" ] || continue
        _id="$(sysval "$_u/idVendor"):$(sysval "$_u/idProduct")"
        _chip=$(known_nic_id "$_id") || continue
        _has_net=0
        for _i in "$_u"/*:*/net/*; do [ -e "$_i" ] && _has_net=1; done
        if [ "$_has_net" = 0 ]; then
            status_issue "USB adapter $_id ($_chip) is plugged in, but no driver made a network device for it."
            status_note "This kernel ($(uname -r)) seems to lack a driver for that chip. Try an adapter with another chip, or load a module built for this exact kernel with --module."
        fi
    done

    echo
    log "$CYAN" "USB network drivers on this kernel"
    _list=""
    _hd=$(hook_setting DRIVER)
    _seen=""
    # Drivers built into the kernel have no .ko file and often no /sys/module
    # folder, so lsmod never shows them: modules.builtin lists them, and a
    # registered USB driver has a folder under /sys/bus/usb/drivers
    _bif="$(mod_dir)/modules.builtin"
    for _m in r8152 $_hd r8152_oot ax88179_178a asix cdc_ether cdc_ncm smsc95xx lan78xx usbnet; do
        case " $_seen " in *" $_m "*) continue ;; esac
        _seen="$_seen $_m"
        _ko=$(find "$(mod_dir)" -name "$_m.ko*" 2>/dev/null | head -n 1)
        if grep -q "/$_m\.ko\$" "$_bif" 2>/dev/null; then
            _list="$_list $_m(built in)"
        elif [ -d "$SYS_MODULES/$_m" ]; then
            _list="$_list $_m(loaded)"
        elif [ -d "$USB_DRIVERS/$_m" ] && [ -z "$_ko" ]; then
            _list="$_list $_m(built in)"
        elif [ -n "$_ko" ]; then
            _list="$_list $_m(file)"
        fi
    done
    if [ -n "$_list" ]; then echo "  ${_list# }"; else echo "  none found in the kernel, /sys/module or the modules folder"; fi

    _hm=$(hook_setting MODULE)
    if [ -n "$_hm" ]; then
        if [ ! -r "$_hm" ]; then
            status_issue "The driver module $_hm is missing. Run 'get-driver' and 'install --module' again, or 'install --no-module'."
        else
            _hk=$(module_kernel "$_hm")
            if ! module_fits "$_hm"; then
                _hw=$(hook_setting KERNEL)
                _hx="The driver module is built for kernel ${_hk:-unknown}, but the TV now runs $(uname -r)"
                if [ -n "$_hw" ] && [ "$_hw" != "$(uname -r)" ]; then
                    _hx="$_hx (it was $_hw when you set it up, so a firmware update changed it)"
                else
                    _hx="$_hx, probably after a firmware update"
                fi
                _hx="$_hx.  It won't be loaded, so the adapter stays on the TV's own driver."
                if _hr=$(driver_for_now); then
                    _hx="$_hx  A driver is known for the new kernel and your adapter: run 'get-driver', then 'install --module $DRIVER_DIR/$(echo "$_hr" | awk '{print $3}')'."
                elif pick_experimental "$(uname -r)" >/dev/null; then
                    _hx="$_hx  There's a new driver to test for this kernel: run 'test-driver'."
                else
                    _hx="$_hx  No driver is known for this kernel yet.  Run 'report' and open an issue, so one can be built."
                fi
                status_issue "$_hx"
            fi
            _hs=$(hook_setting MODULE_SHA)
            if [ -n "$_hs" ] && command -v sha256sum >/dev/null 2>&1 && [ "$(sha256sum "$_hm" | awk '{print $1}')" != "$_hs" ]; then
                status_issue "The driver module changed since it was installed, so it won't be loaded. Run 'install' again if you replaced it on purpose."
            fi
            if [ "$(driver_offer)" = newer ]; then
                status_note "A newer build of this driver is ready (no false RX errors, and faster downloads on USB 2.0): run 'get-driver', then 'install --module $_hm'."
            fi
        fi
    fi
    _bi=$(find_builtin_nic)
    _usb=$(find_usb_nic)
    _ud=""
    [ -n "$_usb" ] && _ud=$(nic_driver "$_usb")
    case "$_ud" in cdc_ncm|cdc_ether)
        _ui=$(readlink -f "$NET/$_usb/device" 2>/dev/null); _ui=${_ui##*/}; _ui=${_ui%%:*}
        if [ -n "$_hd" ]; then
            status_note "$_usb is still on $_ud, not $_hd. Run 'apply', or check $LOG_FILE."
        elif [ -d "$USB_DRIVERS/r8152" ] && [ "$(sysval "$USB_DEVS/$_ui/idVendor")" = 0bda ] \
            && [ -n "$(sysval "$USB_DEVS/$_ui/bConfigurationValue")" ] && [ "$(sysval "$USB_DEVS/$_ui/bConfigurationValue")" != 1 ]; then
            if [ "$(cut -d' ' -f1 "$REALTEK_STATE" 2>/dev/null)" = failed ]; then
                _rx=""
                if [ "$(driver_offer)" = available ]; then _rx="  A driver is known for this kernel and adapter: run 'get-driver'."
                elif pick_experimental "$(uname -r)" >/dev/null; then _rx="  There's a new driver to test for this kernel: run 'test-driver'."
                fi
                status_note "Realtek mode was tried, but the kernel's r8152 didn't take your adapter, so it's back on the generic $_ud driver.$_rx"
            elif [ "$REALTEK_MODE" = 0 ] || [ "$(hook_setting REALTEK_MODE)" = 0 ]; then
                status_note "This kernel has r8152, but your Realtek adapter is in its standard USB mode, where only the generic $_ud driver can use it.  Realtek mode switches it over: install --realtek-mode, then apply."
            else
                status_note "This kernel has r8152, but your Realtek adapter is in its standard USB mode, where only the generic $_ud driver can use it.  Run 'apply' (or reboot) and Realtek mode switches it over."
            fi
        elif [ "$(driver_offer)" = available ]; then
            status_note "$_usb uses the generic $_ud driver. A better driver is known for this kernel and adapter: run 'get-driver'."
        fi ;;
    esac
    if sig_enforced && { [ -z "$_usb" ] || [ -n "$(hook_setting MODULE)" ]; }; then
        status_note "$SIG_MSG"
    fi
    if [ -z "$_usb" ] && [ -z "$_hd" ] && [ "$(driver_offer)" = available ]; then
        status_note "Your adapter has no driver on this TV, but one is known for this kernel and adapter: run 'get-driver'."
    fi
    if { [ -e "$AUTOBIND_HOOK" ] || [ -L "$AUTOBIND_HOOK" ]; }; then
        if [ -n "$_hd" ]; then
            status_issue "DonZoomik's r8152-autobind hook and --module both manage the driver. Keep one: sh /home/root/r8152-autobind.sh uninstall"
        else
            status_note "DonZoomik's r8152-autobind hook is installed. 'install --module' can do the same job inside LG-USB-2-ETH0."
        fi
    fi
    case "$(hook_state)" in
        enabled|legacy|legacy-disabled)
            [ "$_usb_seen" = 0 ] && status_note "The hook is on, but no adapter is visible now, so a boot right now would change nothing." ;;
    esac
    if [ -n "$_usb" ] && [ "$_usb" != eth0 ] && [ "$(hook_state)" = enabled ]; then
        status_note "The adapter is $_usb, not eth0 yet. Reboot, run 'apply', or check $LOG_FILE."
    fi
    if [ "$_usb" = eth0 ] && [ "$(sysval "$NET/eth0/carrier" 2>/dev/null)" = 1 ] && [ -n "$_def" ] && [ "$_def" != eth0 ]; then
        status_note "Traffic goes out $_def, not the adapter. webOS prefers Wi-Fi while it's connected: turn Wi-Fi off in the TV's settings, or unplug and replug the network cable."
    fi
    # The same address on Wi-Fi and eth0 breaks the TV's connection
    _e4=$(iface_ipv4 eth0)
    _e4=${_e4%/*}
    if [ -n "$_e4" ]; then
        for _p in "$NET"/*; do
            _n=${_p##*/}
            case "$_n" in eth0|p2p*) continue ;; esac
            is_wifi "$_n" || continue
            _w4=$(iface_ipv4 "$_n")
            [ "${_w4%/*}" = "$_e4" ] && status_issue "Wi-Fi and eth0 both use $_e4, so traffic goes out either one at random and apps lose their connection.  Give Wi-Fi its own address: in the TV's Wi-Fi settings, under Advanced settings, turn on Set automatically."
        done
    fi
    if [ "$(hook_setting BLOCK_UPDATES)" != 1 ]; then
        if fwb_blocking; then
            status_note "FW Block blocks firmware updates on this TV, so the update block here isn't needed."
        elif [ -e "${LGU2E_ROOT}/var/luna/preferences/webosbrew_block_updates" ]; then
            status_note "The Homebrew Channel blocks four of LG's update servers, but misses others.  install --block-updates closes the rest."
        else
            status_note "Firmware updates aren't blocked.  An update can remove root for good: install with --block-updates, or turn on Block system updates in the Homebrew Channel."
        fi
    else
        fw_usable || status_note "This TV's kernel has no firewall (iptables can't use its filter table), so the update block can't add its rule for the server LG's updater reaches by IP.  Everything else in the block works."
        if [ -n "$(upd_stat_get leakBoot)" ] && [ "$(upd_stat_get leakBoot)" = "$(upd_this_boot)" ]; then
            _lk=$(upd_stat_get leak)
            _lks=${_lk%% *}
            _lkv=${_lk#* }
            status_note "At this start, LG's update check got through ${_lks}s in, before the block could start, and was offered $_lkv.  The block removed it.  Only blocking LG's update servers on your router stops this check: see the README."
        fi
        [ -n "$(ago_week "$(upd_stat_get found)")" ] && status_note "webOS found a firmware update in the last week.  The update block removed it before it could install."
        [ -n "$(ago_week "$(upd_stat_get lastCancel)")" ] && status_note "A firmware download started in the last week, and the update block stopped it."
        _sw=$(upd_stat_get fixedWhat | tr , ' ')
        [ -n "$(ago_week "$(upd_stat_get fixed)")" ] && status_note "Something undid part of the update block in the last week ($_sw).  It was put back."
    fi
    _ld=$(link_drops_day)
    [ "${_ld:-0}" -gt 1 ] && status_note "eth0 lost its cable link $_ld times in the last day.  Check the cable and its plugs, try another port on the router, or turn on --eee-off.  The app's report lists when."
    hbc_undo_backport check && status_note "Version 2.11.28 added a file to the Homebrew Channel's permissions.  Run app-access to take it back out."
    [ -f "$WIFI_MARK" ] && status_note "The Wi-Fi fallback turned Wi-Fi on because eth0 lost its cable link.  It turns Wi-Fi off again once the cable works for ${WIFI_BACK_SECS}s."
    [ "$_wired_up" -gt 1 ] && status_note "Both wired ports have a cable. Unplug the built-in one, or traffic may take the slower port."
    if [ "$_usb" = eth0 ]; then
        echo
        log "$GREEN" "The USB adapter is eth0${_bi:+ and the built-in port is $_bi}."
        echo "  $(wake_path_text)"
    fi

    if [ -s "$LOG_FILE" ]; then
        echo
        log "$CYAN" "Last log lines ($LOG_FILE)"
        tail -n 6 "$LOG_FILE" | sed 's/^/  /'
    fi
    echo
    if [ "$ISSUES" = 0 ]; then log "$GREEN" "No problems found."; else log "$RED" "$ISSUES problem(s) found."; fi
    if [ -n "$NOTES" ]; then
        log "$YELLOW" "Notes:"
        printf '%s\n' "$NOTES" | sed '1d'
    fi
    return 0
}
# How the TV can be turned on over the network once the adapter is eth0.
# Standby resets the TV's USB ports, so the adapter can't be counted on to
# wake it: LG's "Turn on via Wi-Fi" listens on Wi-Fi, and on the built-in
# port when it has a cable.  Prints wifi, builtin, or none.
# The TV's USB controller can do USB 3.0: a root hub at 5000 Mbit/s or more.
# That doesn't mean a port is wired for it: a 2022 C2 has USB 3.0 root hubs
# but only USB 2.0 ports, so the hint built on this says "if".
has_usb3() {
    for _u3 in "$USB_DEVS"/usb*; do
        case "$(sysval "$_u3/speed" 2>/dev/null)" in 5000|10000|20000) return 0 ;; esac
    done
    return 1
}
wake_path() {
    _bp=$(find_builtin_nic)
    if [ -n "$_bp" ] && [ "$(sysval "$NET/$_bp/carrier" 2>/dev/null)" = 1 ]; then echo builtin; return 0; fi
    for _wp in "$NET"/*; do
        is_wifi "${_wp##*/}" || continue
        # p2p0 is Wi-Fi Direct, not the Wi-Fi the TV wakes on
        case "${_wp##*/}" in p2p*) continue ;; esac
        [ "$(sysval "$_wp/carrier" 2>/dev/null)" = 1 ] && { echo "wifi ${_wp##*/}"; return 0; }
    done
    echo none
}
wake_path_text() {
    case "$(wake_path)" in
        builtin) echo "Turning the TV on over the network (Turn on via Wi-Fi, apps, Home Assistant) goes through the built-in port, which has a cable.  Wake it by $(find_builtin_nic)'s MAC, $(nic_mac "$(find_builtin_nic)")." ;;
        wifi*) _wn=$(wake_path); _wn=${_wn#wifi }
            echo "Turning the TV on over the network (Turn on via Wi-Fi, apps, Home Assistant) goes through Wi-Fi, not the adapter: standby resets the USB ports.  Wake it by $_wn's MAC, $(nic_mac "$_wn")." ;;
        *) echo "Nothing can turn the TV on over the network right now: standby resets the USB ports, so the adapter can't, and Wi-Fi is off with no cable in the built-in port.  Leave Wi-Fi connected if you use Turn on via Wi-Fi." ;;
    esac
}

status_issue() { log "$RED" "  ! $1"; ISSUES=$((ISSUES + 1)); ISSUE_LIST="$ISSUE_LIST
$1"; }
status_note() { NOTES="$NOTES
  - $1"; }

# === JSON status (for the TV app) ===
# Control characters (all but newline), listed one by one: older busybox tr
# (a 2018 B8 on webOS 4) doesn't read a range after an escape like \000-\011,
# so it deleted every '-' instead and paths in the JSON lost their dashes
# (issue #22)
JSON_CTRL=$(printf '\001\002\003\004\005\006\007\010\011\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037')
json_esc() { printf '%s' "$1" | tr -d "$JSON_CTRL" | sed 's/\\/\\\\/g; s/"/\\"/g' | awk 'NR > 1 {printf "\\n"} {printf "%s", $0}'; }
js() { printf '"%s"' "$(json_esc "$1")"; }
jb() { if [ "$1" = 1 ]; then printf true; else printf false; fi; }
# A JSON number, or null for anything that isn't one
jn() { case "$1" in ''|*[!0-9.]*|.*|*.) printf null ;; *) printf '%s' "$1" ;; esac; }
# ago_week TIME: prints something if it's a time in the last 7 days
ago_week() {
    case "$1" in ''|*[!0-9]*) return 0 ;; esac
    [ $(( $(date +%s) - $1 )) -lt 604800 ] && echo 1
    return 0
}
# How many times eth0 lost its cable link in the last day (not in standby)
link_drops_day() {
    [ -s "$LINK_LOG" ] || { echo 0; return 0; }
    awk -v since=$(( $(date +%s) - 86400 )) '$2 == "lost" && $1 >= since { c++ } END { print c + 0 }' "$LINK_LOG"
}
# The connection history, newest first, for the report: up to 5 (the
# report goes into a QR code, so it stays short)
links_text() {
    [ -s "$LINK_LOG" ] || return 0
    tail -n 5 "$LINK_LOG" | awk -v now="$(date +%s)" '$1 ~ /^[0-9]+$/ {
            a = now - $1
            w = (a < 3600 ? int(a / 60) "m" : (a < 172800 ? int(a / 3600) "h" : int(a / 86400) "d"))
            d = ""; for (i = 3; i <= NF; i++) d = d " " $i
            if ($2 == "back") { split(d, b, " "); d = " after " (b[1] == "-" ? "?" : b[1] "s") (b[2] == "-" ? "" : ", " b[2] "M") }
            l[++c] = "  " w " ago: " $2 d }
        END { for (i = c; i >= 1; i--) print l[i] }'
}

# The connection history as JSON, newest first: up to 20
links_json() {
    [ -s "$LINK_LOG" ] || { printf '[]'; return 0; }
    tail -n 20 "$LINK_LOG" | awk '$1 ~ /^[0-9]+$/ && $2 ~ /^[a-z]+$/ {
            d = ""; for (i = 3; i <= NF; i++) { if (i > 3) d = d " "; d = d $i }
            gsub(/[^0-9A-Za-z .-]/, "", d)
            l[++c] = "{\"at\":" $1 ",\"kind\":\"" $2 "\",\"detail\":\"" d "\"}" }
        END { printf "["; for (i = c; i >= 1; i--) printf "%s%s", l[i], (i > 1 ? "," : ""); printf "]" }'
}
# A JSON array from lines, skipping empty ones and the "  - " note prefix
jarr() {
    printf '['
    _first=1
    printf '%s\n' "$1" | while IFS= read -r _l; do
        _l=${_l#  - }
        [ -n "$_l" ] || continue
        [ "$_first" = 1 ] || printf ','
        _first=0
        js "$_l"
    done
    printf ']'
}

# nic_json NAME: one interface as a JSON object, or null
nic_json() {
    if [ -z "$1" ] || [ ! -e "$NET/$1" ]; then printf null; return; fi
    _jp="$NET/$1"
    _jc=$(sysval "$_jp/carrier" 2>/dev/null)
    _js=$(sysval "$_jp/speed" 2>/dev/null)
    case "$_js" in ''|-1|*[!0-9]*) _js=0 ;; esac
    printf '{"name":%s,"driver":%s,"mac":%s,"carrier":%s,"speed":%s,"duplex":%s,"ip":%s' \
        "$(js "$1")" "$(js "$(nic_driver "$1")")" "$(js "$(nic_mac "$1")")" \
        "$(jb "$([ "$_jc" = 1 ] && echo 1)")" "$_js" "$(js "$(nic_duplex "$1")")" "$(js "$(iface_ipv4 "$1")")"
    if is_usb_nic "$1"; then
        _jid="$(sysval "$_jp/device/../idVendor"):$(sysval "$_jp/device/../idProduct")"
        printf ',"id":%s,"chip":%s,"bus":%s' "$(js "$_jid")" "$(js "$(known_nic_id "$_jid")")" \
            "$(js "$(speed_label "$(sysval "$_jp/device/../speed")")")"
    fi
    printf '}'
}

# The updater's check at start that got through this start, as JSON
upd_leak_json() {
    _jb=$(upd_stat_get leakBoot)
    if [ -n "$_jb" ] && [ "$_jb" = "$(upd_this_boot)" ]; then
        _jl=$(upd_stat_get leak)
        printf '{"sec":%s,"version":%s}' "$(js "${_jl%% *}")" "$(js "${_jl#* }")"
    else
        printf null
    fi
}
show_json() {
    # Reuse every check from 'status', with its text thrown away
    { show_status; } > /dev/null 2>&1
    tv_info
    _ju=$(find_usb_nic)
    _jbi=$(find_builtin_nic)
    # The main Wi-Fi interface: wlan* first, never a p2p* (Wi-Fi Direct) one
    _jw=""
    for _p in "$NET"/wlan* "$NET"/*; do
        _n=${_p##*/}
        case "$_n" in p2p*) continue ;; esac
        [ -e "$_p" ] && is_wifi "$_n" && { _jw=$_n; break; }
    done
    _jpid=$(watcher_pid) || _jpid=""
    _kd=0; _kf=""; _kp=""
    if _k=$(pick_driver "$(uname -r)"); then
        _kd=1
        # shellcheck disable=SC2086 # split the fields on purpose
        set -- $_k
        _kf="$DRIVER_DIR/$3"
        _kp=$4
    fi
    _ab=0; { [ -e "$AUTOBIND_HOOK" ] || [ -L "$AUTOBIND_HOOK" ]; } && _ab=1
    # The version the last in-app update installed, so the app can show
    # what's new once it opens again
    _jupd=$(sed -n 's/^Updated the app to \([0-9][0-9.]*\)\.$/\1/p' "$LOG_FILE" 2>/dev/null | tail -n 1)
    printf '{"version":%s,"updatedTo":%s,"model":%s,"webos":%s,"webosRelease":%s,"firmware":%s,"kernel":%s,' \
        "$(js "$VERSION")" "$(js "$_jupd")" "$(js "$TV_MODEL")" "$(js "$WEBOS_NAME")" "$(js "$WEBOS_RELEASE")" "$(js "$FIRMWARE")" "$(js "$(uname -r)")"
    printf '"updates":{"check":%s,"hbcBlock":%s,"missingHosts":%s,"firewall":%s,"tries":%s,"lastTry":%s,"found":%s,"fixed":%s,"fixedWhat":%s,"serverFlag":%s,"auto":%s,"phone":%s,"cancelled":%s,"lastCancel":%s,"keptBy":%s,"leak":%s},' \
        "$(js "$(upd_setting)")" "$(jb "$([ -e "${LGU2E_ROOT}/var/luna/preferences/webosbrew_block_updates" ] && echo 1)")" \
        "$(js "$(upd_missing_hosts | sed 's/ $//')")" "$(jb "$(fw_usable && upd_fw_rule && echo 1)")" \
        "$(jn "$(upd_stat_get tries)")" "$(jn "$(upd_stat_get last)")" "$(jn "$(upd_stat_get found)")" "$(jn "$(upd_stat_get fixed)")" "$(js "$(upd_stat_get fixedWhat)")" "$(js "$(upd_server_switch)")" "$(js "$(upd_auto_setting)")" \
        "$(js "$(phone_state)")" "$(jn "$(upd_stat_get cancelled)")" "$(jn "$(upd_stat_get lastCancel)")" "$(js "$(upd_kept_by)")" "$(upd_leak_json)"
    printf '"remoteSupport":{"missingHosts":%s,"missingIps":%s},' "$(js "$(rs_missing_hosts | sed 's/ $//')")" "$(js "$(rs_missing_ips | sed 's/ $//')")"
    printf '"links":%s,"eee":{"tool":%s,"state":%s},' "$(links_json)" "$(jb "$(eee_tool > /dev/null && echo 1)")" "$(js "$(eee_state)")"
    printf '"hook":{"state":%s,"link":%s,"wait":%s,"mac":%s,"module":%s,"driver":%s,"watch":%s,"wifiFallback":%s,"wifiFallbackOn":%s,"wifiWake":%s,"wifiWakeHandoff":%s,"blockUpdates":%s,"ipv6Off":%s,"eeeOff":%s,"hideWiredToast":%s,"blockRemoteSupport":%s,"blockPhone":%s,"stopDownloads":%s,"realtekMode":%s,"running":%s,"pid":%s},' \
        "$(js "$(hook_state)")" "$(js "$(readlink "$HOOK" 2>/dev/null)")" "$(js "$(hook_setting WAIT_SECS)")" \
        "$(js "$(hook_setting PIN_MAC)")" "$(js "$(hook_setting MODULE)")" "$(js "$(hook_setting DRIVER)")" \
        "$(jb "$(hook_setting WATCH)")" "$(jb "$(hook_setting WIFI_FALLBACK)")" "$(jb "$([ -f "$WIFI_MARK" ] && echo 1)")" \
        "$(jb "$(hook_setting WIFI_WAKE)")" "$(jb "$([ -f "$WAKE_MARK" ] && echo 1)")" "$(jb "$(hook_setting BLOCK_UPDATES)")" "$(jb "$(hook_setting IPV6_OFF)")" \
        "$(jb "$(hook_setting EEE_OFF)")" "$(jb "$(hook_setting HIDE_WIRED_TOAST)")" "$(jb "$(hook_setting BLOCK_RS)")" "$(jb "$([ "$(hook_setting BLOCK_PHONE)" != 0 ] && echo 1)")" "$(jb "$([ "$(hook_setting STOP_DL)" != 0 ] && echo 1)")" \
        "$(jb "$([ "$(hook_setting REALTEK_MODE)" != 0 ] && echo 1)")" \
        "$(jb "$([ -n "$_jpid" ] && echo 1)")" "$(js "$_jpid")"
    printf '"kernelAtSetup":%s,"sigEnforced":%s,' "$(js "$(hook_setting KERNEL)")" "$(jb "$(sig_enforced && echo 1)")"
    printf '"realtek":{"r8152":%s,"result":%s},' \
        "$(jb "$([ -d "$USB_DRIVERS/r8152" ] && echo 1)")" "$(js "$(cut -d' ' -f1 "$REALTEK_STATE" 2>/dev/null)")"
    printf '"adapter":%s,"adapterIsEth0":%s,"builtin":%s,"wifi":%s,' \
        "$(nic_json "$_ju")" "$(jb "$([ "$_ju" = eth0 ] && echo 1)")" "$(nic_json "$_jbi")" "$(nic_json "$_jw")"
    printf '"defaultRoute":%s,"knownDriver":%s,"driverOffer":%s,"driverFile":%s,"driverPage":%s,"driverDownloaded":%s,"autobindHook":%s,' \
        "$(js "$(def_iface)")" "$(jb "$_kd")" "$(js "$(driver_offer)")" "$(js "$_kf")" "$(js "$_kp")" \
        "$(jb "$([ -n "$_kf" ] && [ -f "$_kf" ] && echo 1)")" "$(jb "$_ab")"
    # A driver to test: only when no tested one fits (or is set up already)
    drvtest_settle
    _xa=0 _xok=0 _xfo=""
    case "$(driver_offer)" in none|wrong-kernel) _xn=1 ;; *) _xn=0 ;; esac
    if [ "$_xn" = 1 ] && _x=$(experimental_driver "$(uname -r)"); then
        _xa=1
        # shellcheck disable=SC2086 # split the fields on purpose
        set -- $_x
        _xfo=$4
        pick_experimental "$(uname -r)" > /dev/null && _xok=1
        # Not when the adapter plugged in already has a driver and none of
        # these is for it: nothing to gain from a test then
        if [ "$_xok" = 0 ] && [ -n "$(find_usb_nic)" ] && [ "$(drvtest_get state)" != running ] && [ -z "$(drvtest_get result)" ]; then _xa=0; fi
    fi
    printf '"driverTest":{"available":%s,"adapterOk":%s,"folder":%s,"state":%s,"result":%s},' \
        "$(jb "$_xa")" "$(jb "$_xok")" "$(js "$_xfo")" "$(js "$(drvtest_get state)")" "$(js "$(drvtest_get result)")"
    if [ -n "$(speed_get down)$(speed_get up)" ]; then
        printf '"speed":{"interface":%s,"server":%s,"pingMs":%s,"downMbps":%s,"upMbps":%s,"ipv6Broken":%s,"at":%s},' \
            "$(js "$(speed_get iface)")" "$(js "$(speed_get server)")" "$(jn "$(speed_get ping)")" \
            "$(jn "$(speed_get down)")" "$(jn "$(speed_get up)")" "$(jb "$(speed_get ipv6)")" "$(jn "$(speed_get at)")"
    else
        printf '"speed":null,'
    fi
    printf '"speedHistory":%s,' "$(speed_history_json)"
    printf '"speedServer":{"choice":%s,"name":%s},' "$(js "$(speed_choice)")" "$(js "$(speed_choice_label "$(speed_choice)")")"
    printf '"issues":%s,"notes":%s,"log":%s}\n' "$(jarr "$ISSUE_LIST")" "$(jarr "$NOTES")" "$(jarr "$(tail -n 8 "$LOG_FILE" 2>/dev/null)")"
}

# Hide the device-specific half of a MAC address in reports
# === Speed test ===
# Cloudflare's speed test endpoints by default: no account, and the nearest of
# their servers answers.  Several streams at once, for a few seconds each way,
# like speed.cloudflare.com itself.  A worker repeats transfers until its time
# is up and reports its own rate, and the rates add up.
# Where Cloudflare is blocked or throttled (Russia cuts connections to it after
# about 16 KB), Auto uses the closest LibreSpeed server instead, and any of
# them can be picked with speed-server.
SPEED_URL=${LGU2E_SPEED_URL:-https://speed.cloudflare.com}
# The connection check's first try at the internet (answers 204, no body)
NET_CHECK_URL=${LGU2E_NET_CHECK_URL:-http://connectivitycheck.gstatic.com/generate_204}
NET_CHECK_NAME=www.google.com
SPEED_SECS=${LGU2E_SPEED_SECS:-6}
SPEED_STREAMS=4
SPEED_CHUNK=25000000
SPEED_FILE="$RUN_DIR/lg-usb-2-eth0.speed"
# Cloudflare answered 429 (too many tests in a row from this address)
SPEED_LIMITED="$RUN_DIR/lg-usb-2-eth0.speed.limited"
# The server picked for the test: auto, cloudflare, or a LibreSpeed server's URL
SPEED_CHOICE="${LGU2E_ROOT}/var/lib/webosbrew/lg-usb-2-eth0.speedserver"
# LibreSpeed servers, from librespeed.org's public list (November 2026).  Each
# answers garbage.php (download) and empty.php (upload).  "URL|biggest upload
# it takes, in bytes|name".  All were checked with the same curl calls the test
# makes; the ones that refused them, or were too slow to measure with, are out.
SPEED_LIBRE='https://ams.speedtest.clouvider.net/backend|4000000|Amsterdam, Netherlands (Clouvider)
https://amsspeed.sharktech.net/backend|16000000|Amsterdam, Netherlands (Sharktech)
https://atl.speedtest.clouvider.net/backend|4000000|Atlanta, USA (Clouvider)
https://speedtest1.sox.rs/librespeed/backend|16000000|Belgrade, Serbia (SOX)
https://chispeed.sharktech.net/backend|16000000|Chicago, USA (Sharktech)
https://denspeed.sharktech.net/backend|16000000|Denver, USA (Sharktech)
https://fra.speedtest.clouvider.net/backend|4000000|Frankfurt, Germany (Clouvider)
https://speed.fs-it.systems/backend|16000000|Frankfurt, Germany (FS IT-Systeme)
https://mispeed.rackgenius.com/backend|1000000|Grand Rapids, USA (RackGenius)
https://lasspeed.sharktech.net/backend|16000000|Las Vegas, USA (Sharktech)
https://lon.speedtest.clouvider.net/backend|4000000|London, UK (Clouvider)
https://la.speedtest.clouvider.net/backend|4000000|Los Angeles, USA (Clouvider)
https://laxspeed.sharktech.net/backend|16000000|Los Angeles, USA (Sharktech)
https://nyc.speedtest.clouvider.net/backend|4000000|New York, USA (Clouvider)
https://speedtest.kamilszczepanski.com|1000000|Poznan, Poland (INEA)
https://speedtest.cesnet.cz/backend|16000000|Prague, Czech Republic (CESNET)
https://librespeed.turris.cz/backend|16000000|Prague, Czech Republic (Turris)
https://st-be-rm2.infra.garr.it|16000000|Rome, Italy (GARR)'
[ -n "${LGU2E_SPEED_LIBRE:-}" ] && SPEED_LIBRE=$LGU2E_SPEED_LIBRE

# speed_choice: the saved choice, auto if there's none
speed_choice() { _c=$(head -n 1 "$SPEED_CHOICE" 2>/dev/null); echo "${_c:-auto}"; }
# speed_libre_get URL FIELD: a listed server's biggest upload (2) or name (3)
speed_libre_get() {
    printf '%s\n' "$SPEED_LIBRE" | awk -F'|' -v u="$1" -v f="$2" '$1 == u { print $f; exit }'
}
# speed_choice_label CHOICE: what to call it: Auto, Cloudflare, a city, or
# the host name of your own server
speed_choice_label() {
    case "$1" in
        auto|'') echo Auto ;;
        cloudflare) echo Cloudflare ;;
        *) _cl=$(speed_libre_get "$1" 3); echo "${_cl:-$(echo "$1" | sed 's|^[a-z]*://||; s|/.*||')}" ;;
    esac
}

# speed_cf_check: Cloudflare lets a 200 kB download through.  Russia cuts
# connections to Cloudflare after about 16 KB, which stalls here.  Sets
# _cfcolo to Cloudflare's city code.  A 429 (too many tests in a row) still
# counts as reachable: the test then says it was limited.
speed_cf_check() {
    _cfh="$RUN_DIR/lg-usb-2-eth0.cfh"
    mkdir -p "$RUN_DIR" 2>/dev/null
    _cfr=$(curl ${SP_IP:+"$SP_IP"} -s -D "$_cfh" -o /dev/null --max-time 6 -w '%{size_download} %{time_total} %{time_pretransfer} %{http_code}' "$SPEED_URL/__down?bytes=200000" 2>/dev/null)
    _cfcolo=$(tr -d '\r' < "$_cfh" 2>/dev/null | sed -n 's/^[Cc]olo: *//p' | head -n 1)
    rm -f "$_cfh"
    case "$_cfr" in
        *' 429') return 0 ;;
        *' 2'??) [ "${_cfr%% *}" -ge 200000 ] 2>/dev/null ;;
        *) return 1 ;;
    esac
}
# speed_libre_check URL: a LibreSpeed server there sends a full 1 MiB
speed_libre_check() {
    _lr=$(curl ${SP_IP:+"$SP_IP"} -s -o /dev/null --max-time 6 -w '%{size_download} %{time_total} %{time_pretransfer} %{http_code}' "$1/garbage.php?ckSize=1" 2>/dev/null)
    case "$_lr" in *' 2'??) [ "${_lr%% *}" -ge 1048576 ] 2>/dev/null ;; *) return 1 ;; esac
}
# speed_libre_pings: "ms URL" for each listed server that answers, closest
# first.  All at once, so it takes 4 seconds at most.
speed_libre_pings() {
    _lp="$RUN_DIR/lg-usb-2-eth0.lp"
    mkdir -p "$RUN_DIR" 2>/dev/null
    printf '%s\n' "$SPEED_LIBRE" | {
        _li=0
        while IFS='|' read -r _lu _lm _ln; do
            [ -n "$_lu" ] || continue
            _li=$((_li + 1))
            curl ${SP_IP:+"$SP_IP"} -s -o /dev/null --max-time 4 -w "%{time_connect} %{time_namelookup} %{http_code} $_lu\n" "$_lu/empty.php" > "$_lp.$_li" 2>/dev/null &
        done
        wait
    }
    cat "$_lp".* 2>/dev/null | awk '$3 ~ /^2/ && $1 > 0 { printf "%.0f %s\n", ($1 - $2) * 1000, $4 }' | sort -n
    rm -f "$_lp".*
}

# speed_pick: the server for this test, from the saved choice.  Sets SP_KIND
# (cloudflare or librespeed), SP_BASE, SP_MAX (biggest upload), SP_NAME, and
# SP_MOVED=1 when Auto moved off a blocked Cloudflare.
speed_pick() {
    _choice=$(speed_choice)
    SP_MOVED=0
    case "$_choice" in
        auto|cloudflare)
            if speed_cf_check; then
                SP_KIND=cloudflare; SP_BASE=$SPEED_URL; SP_MAX=$SPEED_CHUNK; SP_NAME="Cloudflare${_cfcolo:+ $_cfcolo}"
                return 0
            fi
            [ "$_choice" = auto ] || error_exit "Cloudflare didn't let the test through.  Where it's blocked or throttled (like in Russia), choose another server: Speed test server in the app, or speed-server.  If the TV is offline, check its connection."
            SP_MOVED=1
            for _pu in $(speed_libre_pings | awk '{ print $2 }' | head -n 4); do
                if speed_libre_check "$_pu"; then
                    SP_KIND=librespeed; SP_BASE=$_pu; SP_MAX=$(speed_libre_get "$_pu" 2); SP_NAME=$(speed_libre_get "$_pu" 3)
                    return 0
                fi
            done
            error_exit "Couldn't reach Cloudflare or any of the other speed test servers.  Check the TV's internet connection." ;;
        *)
            speed_libre_check "$_choice" || error_exit "The speed test server $(speed_choice_label "$_choice") didn't answer.  Choose another one, or Auto: Speed test server in the app, or speed-server."
            SP_KIND=librespeed; SP_BASE=$_choice; SP_MAX=$(speed_libre_get "$_choice" 2); SP_NAME=$(speed_choice_label "$_choice") ;;
    esac
}
# speed_urls: the download, upload and ping URLs for SP_KIND and SP_BASE
speed_urls() {
    SP_MAX=${SP_MAX:-1000000}
    if [ "$SP_KIND" = librespeed ]; then
        SP_DOWN="$SP_BASE/garbage.php?ckSize=25"; SP_UP="$SP_BASE/empty.php"; SP_PING="$SP_BASE/empty.php"
    else
        SP_DOWN="$SP_BASE/__down?bytes=$SPEED_CHUNK"; SP_UP="$SP_BASE/__up"; SP_PING="$SP_BASE/__down?bytes=0"
    fi
}

# speed_worker down|up OUTFILE: write "bytes seconds" for this stream
speed_worker() {
    _se=$(( $(date +%s) + SPEED_SECS ))
    _sb=0; _st=0; _sn=0
    # Upload size: 500 kB first, then sized to finish in the time left, up
    # to what the server takes
    _sz=500000
    while [ "$_sn" -lt 20 ]; do
        _sl=$(( _se - $(date +%s) ))
        # Always at least one transfer, even if the clock just ticked over
        if [ "$_sl" -le 0 ]; then
            [ "$_sn" = 0 ] || break
            _sl=1
        fi
        if [ "$1" = down ]; then
            _sr=$(curl ${SP_IP:+"$SP_IP"} -s -o /dev/null --max-time "$_sl" -w '%{size_download} %{time_total} %{time_pretransfer} %{http_code}' "$SP_DOWN" 2>/dev/null)
        else
            # An upload only counts once it finishes: Cloudflare answers when
            # it has the whole body, and one cut off by --max-time gets no
            # answer (its byte count would also include what's still sitting
            # in the send buffer).  A fixed 25 MB never finished on a slower
            # upload, so nothing counted and it showed "?" (#33).
            # dd makes the data faster than head does on the TV.
            _sr=$(dd if=/dev/zero bs=100000 count=$((_sz / 100000)) 2>/dev/null | curl ${SP_IP:+"$SP_IP"} -s -o /dev/null --max-time "$_sl" -X POST \
                -H 'Content-Type: application/octet-stream' -T - -w '%{size_upload} %{time_total} %{time_pretransfer} %{http_code}' "$SP_UP" 2>/dev/null)
        fi
        # Only a 2xx counts: a "429 Too Many Requests" (Cloudflare limits
        # tests run back to back) came back in milliseconds with a few bytes,
        # and was counted as a transfer, which showed 0 Mbit/s
        _sc=${_sr##* }
        case "$_sc" in
            2??) _sr=${_sr% *} ;;
            429) : > "$SPEED_LIMITED"; break ;;
            *) break ;;
        esac
        case "$_sr" in *[0-9]' '[0-9]*' '[0-9]*) ;; *) break ;; esac
        # Count only the time spent moving data: curl's total less its connect
        # and TLS setup, about 0.2 s a transfer on a TV, which made the many
        # smaller uploads read low
        _sr=$(echo "$_sr" | awk '{ t = $2 - $3; if (t <= 0) t = $2; printf "%s %.3f", $1, t }')
        # Nothing moved is a failed transfer, not a speed.  An upload must
        # have sent all of it: some servers answer early, before reading it
        case "${_sr%% *}" in 0|'') break ;; esac
        if [ "$1" = up ] && [ "${_sr%% *}" -lt "$_sz" ]; then break; fi
        _sb=$(awk -v a="$_sb" -v b="${_sr% *}" 'BEGIN { printf "%.0f", a + b }')
        _st=$(awk -v a="$_st" -v b="${_sr#* }" 'BEGIN { printf "%.3f", a + b }')
        _sn=$((_sn + 1))
        # Next upload: what this stream sends in half the time left, so it
        # finishes, from 100 kB up to 25 MB (or the server's limit)
        if [ "$1" = up ]; then
            _sz=$(awk -v b="${_sr% *}" -v t="${_sr#* }" -v l="$(( _se - $(date +%s) ))" -v m="$SP_MAX" \
                'BEGIN { s = (t > 0) ? b / t * l / 2 : m; if (s > m) s = m; if (s < 100000) s = 100000; printf "%d", int(s / 100000) * 100000 }')
        fi
    done
    echo "$_sb $_st" > "$2"
}

# speed_run down|up: Mbit/s over all streams, or nothing if it failed
speed_run() {
    _sp="$RUN_DIR/lg-usb-2-eth0.sp"
    _si=1
    while [ "$_si" -le "$SPEED_STREAMS" ]; do
        speed_worker "$1" "$_sp.$_si" &
        _si=$((_si + 1))
    done
    wait
    cat "$_sp".* 2>/dev/null | awk '$2 > 0 { r += $1 * 8 / $2 / 1000000 } END { if (r > 0) printf "%.0f", r }'
    rm -f "$_sp".*
}

# speed_ping: the fastest of 5 TCP connects, in ms
speed_ping() { speed_connect_ms "$SP_IP" "$SP_PING" 5; }
# speed_connect_ms [-4] URL N: the fastest of N TCP connects there, in ms
speed_connect_ms() {
    _pi=0
    while [ "$_pi" -lt "$3" ]; do
        curl ${1:+"$1"} -s -o /dev/null --max-time 5 -w '%{time_connect} %{time_namelookup}\n' "$2" 2>/dev/null
        _pi=$((_pi + 1))
    done | awk '$1 > 0 { v = ($1 - $2) * 1000; if (m == "" || v < m) m = v } END { if (m != "") printf "%.0f", m }'
}
# speed_v6: SP_IP=-4 and SP_V6=1 when IPv6 is broken on this network.  The
# TV has an IPv6 address and route, so it tries IPv6 first, nothing comes
# back, and every new connection waits about 200 ms before it falls back to
# IPv4 (#37: 206 ms to Cloudflare, 23 ms over IPv4).  The test then runs over
# IPv4, so it measures the network and not that wait.
speed_v6() {
    SP_IP=""; SP_V6=0
    _v6d=$(speed_connect_ms "" "$SPEED_URL/__down?bytes=0" 3)
    _v6f=$(speed_connect_ms -4 "$SPEED_URL/__down?bytes=0" 3)
    [ -n "$_v6d" ] && [ -n "$_v6f" ] || return 0
    [ $((_v6d - _v6f)) -ge 150 ] || return 0
    # And IPv6 on its own doesn't connect at all
    curl -6 -s -o /dev/null --max-time 3 "$SPEED_URL/__down?bytes=0" >/dev/null 2>&1 && return 0
    SP_IP=-4; SP_V6=1
}
V6_SAYS="IPv6 is broken on this network: the TV tries IPv6 first, gets nothing back, and every app waits about 200 ms on each new connection before it falls back to IPv4.  This test used IPv4.  Fix IPv6 on the router, or turn it off on the TV: install --ipv6-off, or Turn off IPv6 in the app."

# speed_set KEY VALUE: remember one result for the report and the app
speed_set() {
    { grep -v "^$1=" "$SPEED_FILE" 2>/dev/null; echo "$1=$2"; } > "$SPEED_FILE.new" && mv -f "$SPEED_FILE.new" "$SPEED_FILE"
}
speed_get() { sed -n "s/^$1=//p" "$SPEED_FILE" 2>/dev/null | head -n 1; }

# Add the finished test to the history (the last 10), with the driver and
# kernel it ran on, so a firmware or driver change shows up in the numbers
# Only a test that measured both ways is kept: a download or upload that
# failed (0, or nothing) would show up as "?" later.  A test that's saved
# again (the same start time) replaces its line instead of adding one.
speed_remember() {
    _rd=$(speed_get down) _ru=$(speed_get up) _ri=$(speed_get iface)
    speed_ok "$_rd" && speed_ok "$_ru" || return 0
    _rdrv=$(nic_driver "$_ri")
    _rat=$(speed_get at | grep . || date +%s)
    mkdir -p "$(dirname "$SPEED_HIST")" 2>/dev/null
    { awk -v a="$_rat" '$1 != a' "$SPEED_HIST" 2>/dev/null | tail -n 9; echo "$_rat $_rd $_ru $(speed_get ping | grep . || echo -) ${_ri:--} ${_rdrv:--} $(uname -r) $(speed_get server | tr ' ' '_' | grep . || echo -)"; } > "$SPEED_HIST.new" \
        && mv -f "$SPEED_HIST.new" "$SPEED_HIST"
}
# A measured speed: a number above 0
speed_ok() { case "$1" in ''|*[!0-9.]*|.*) return 1 ;; esac; awk -v v="$1" 'BEGIN { exit !(v > 0) }'; }

# The history as JSON, newest first
speed_history_json() {
    [ -s "$SPEED_HIST" ] || { printf '[]'; return 0; }
    awk 'function q(s) { return (s == "-" ? "null" : "\"" s "\"") }
        function n(s) { return (s ~ /^[0-9.]+$/ ? s : "null") }
        function srv(s) { if (s == "" || s == "-") return "null"; gsub(/_/, " ", s); gsub(/["\\]/, "", s); return "\"" s "\"" }
        NF >= 7 && $2 + 0 > 0 && $3 + 0 > 0 && !($1 in seen) { seen[$1] = 1; l[++c] = "{\"at\":" n($1) ",\"downMbps\":" n($2) ",\"upMbps\":" n($3) ",\"pingMs\":" n($4) ",\"interface\":" q($5) ",\"driver\":" q($6) ",\"kernel\":" q($7) ",\"server\":" srv($8) "}" }
        END { printf "["; for (i = c; i >= 1; i--) printf "%s%s", l[i], (i > 1 ? "," : ""); printf "]" }' "$SPEED_HIST"
}

speed_test() {
    command -v curl >/dev/null 2>&1 || error_exit "The speed test needs curl, and this TV doesn't have it."
    case "$PHASE" in ''|ping|down|up) ;; *) error_exit "--phase is ping, down or up" ;; esac
    _iface=$(def_iface)
    [ -n "$_iface" ] || error_exit "The TV has no internet connection (no default route)."
    _ping=""; _down=""; _up=""
    if [ -z "$PHASE" ] || [ "$PHASE" = ping ]; then
        [ "$JSON" = 1 ] || info "Speed test over $_iface.  This uses a few hundred MB of data."
        speed_v6
        speed_pick
        speed_urls
        _ping=$(speed_ping)
        [ -n "$_ping" ] || error_exit "Couldn't reach $SP_NAME.  Check the TV's internet connection."
        rm -f "$SPEED_FILE" "$SPEED_LIMITED"
        speed_set ping "$_ping"; speed_set iface "$_iface"; speed_set server "$SP_NAME"; speed_set at "$(date +%s)"
        speed_set kind "$SP_KIND"; speed_set base "$SP_BASE"; speed_set max "$SP_MAX"; speed_set moved "$SP_MOVED"; speed_set ipv6 "$SP_V6"
    else
        # The ping phase picked the server; the app runs the phases one by one
        SP_KIND=$(speed_get kind); SP_BASE=$(speed_get base); SP_MAX=$(speed_get max); SP_NAME=$(speed_get server); SP_MOVED=$(speed_get moved)
        SP_V6=$(speed_get ipv6); SP_IP=""
        [ "$SP_V6" = 1 ] && SP_IP=-4
        [ -n "$SP_BASE" ] || { speed_pick; speed_set kind "$SP_KIND"; speed_set base "$SP_BASE"; speed_set max "$SP_MAX"; speed_set server "$SP_NAME"; speed_set moved "$SP_MOVED"; }
        speed_urls
    fi
    if [ -z "$PHASE" ] || [ "$PHASE" = down ]; then
        _down=$(speed_run down)
        speed_set down "$_down"
    fi
    if [ -z "$PHASE" ] || [ "$PHASE" = up ]; then
        _up=$(speed_run up)
        speed_set up "$_up"
        # A limited test's numbers are too low, so they stay out of the history
        [ -e "$SPEED_LIMITED" ] || speed_remember
    fi
    _lim=0
    [ -e "$SPEED_LIMITED" ] && _lim=1
    if [ "$JSON" = 1 ]; then
        printf '{"interface":%s,"server":%s,"provider":%s,"moved":%s,"ipv6Broken":%s,"pingMs":%s,"downMbps":%s,"upMbps":%s,"limited":%s,"at":%s}\n' \
            "$(js "$_iface")" "$(js "$SP_NAME")" "$(js "$SP_KIND")" "$(jb "${SP_MOVED:-0}")" "$(jb "${SP_V6:-0}")" "${_ping:-null}" "${_down:-null}" "${_up:-null}" "$(jb "$_lim")" "$(speed_get at | grep . || echo null)"
        return 0
    fi
    [ "$SP_V6" = 1 ] && [ -n "$_ping" ] && warn "$V6_SAYS"
    [ "$SP_KIND" = librespeed ] && [ "$SP_MOVED" != 1 ] && [ -n "$_ping" ] && info "$SP_NAME is a backup server, and usually measures lower than Cloudflare.  For your real speed, choose auto: speed-server auto, or Speed test server in the app."
    [ "$SP_MOVED" = 1 ] && [ -n "$_ping" ] && info "Cloudflare looks blocked or throttled on this network, so Auto used the closest other server."
    echo "Speed test over $_iface, to $SP_NAME"
    [ -n "$_ping" ] && echo "  Latency   $_ping ms"
    if [ -z "$PHASE" ] || [ "$PHASE" = down ]; then echo "  Download  ${_down:-failed} ${_down:+Mbit/s}"; fi
    if [ -z "$PHASE" ] || [ "$PHASE" = up ]; then echo "  Upload    ${_up:-failed} ${_up:+Mbit/s}"; fi
    [ "$_lim" = 1 ] && warn "Cloudflare limited this test (too many speed tests from your network in a row), so these numbers are too low and weren't saved.  Try again in 10 to 15 minutes."
    # Earlier tests: measured both ways, and not this one
    _hist=$(awk -v a="$(speed_get at)" 'NF >= 7 && $2 + 0 > 0 && $3 + 0 > 0 && $1 != a' "$SPEED_HIST" 2>/dev/null | tail -n 5)
    if [ -n "$_hist" ]; then
        echo "Earlier tests (down / up Mbit/s, driver, kernel):"
        printf '%s\n' "$_hist" | awk '{ printf "  %s  %s / %s  %s  %s\n", $1, $2, $3, $6, $7 }' | while read -r _ht _hrest; do
            printf '  %s %s\n' "$(date -d "@$_ht" '+%Y-%m-%d %H:%M' 2>/dev/null || echo "$_ht")" "$_hrest"
        done
    fi
}

# speed-server [auto|cloudflare|NUMBER|URL]: show the servers, or choose one
speed_server() {
    if [ -n "$SERVER_ARG" ]; then speed_server_set "$SERVER_ARG"; return; fi
    _cur=$(speed_choice)
    speed_v6
    # The pings and Cloudflare's check run at the same time
    _spf="$RUN_DIR/lg-usb-2-eth0.spp"
    mkdir -p "$RUN_DIR" 2>/dev/null
    speed_libre_pings > "$_spf" &
    _cfok=1; speed_cf_check || _cfok=0
    wait
    if [ "$JSON" = 1 ]; then
        printf '{"choice":%s,"name":%s,"ipv6Broken":%s,"cloudflare":{"ok":%s,"city":%s},"servers":[' "$(js "$_cur")" "$(js "$(speed_choice_label "$_cur")")" "$(jb "$SP_V6")" "$(jb "$_cfok")" "$(js "$_cfcolo")"
        printf '%s\n' "$SPEED_LIBRE" | awk -F'|' -v pf="$_spf" '
            BEGIN { while ((getline l < pf) > 0) { split(l, a, " "); ms[a[2]] = a[1] } }
            $1 != "" { gsub(/["\\]/, "", $3); printf "%s{\"url\":\"%s\",\"name\":\"%s\",\"pingMs\":%s}", (c++ ? "," : ""), $1, $3, ($1 in ms ? ms[$1] : "null") }'
        printf ']}\n'
        rm -f "$_spf"
        return 0
    fi
    echo "Speed test server: $(speed_choice_label "$_cur")"
    [ "$SP_V6" = 1 ] && warn "IPv6 is broken on this network, so these times are over IPv4.  Run a speed test for more."
    echo
    printf '  %-11s %s\n' auto "Cloudflare, or the closest server below if Cloudflare is blocked"
    if [ "$_cfok" = 1 ]; then _cfl="nearest city${_cfcolo:+ $_cfcolo}"; else _cfl="blocked or throttled on this network"; fi
    printf '  %-11s %s\n' cloudflare "Cloudflare: $_cfl"
    printf '%s\n' "$SPEED_LIBRE" | awk -F'|' -v pf="$_spf" '
        BEGIN { while ((getline l < pf) > 0) { split(l, a, " "); ms[a[2]] = a[1] } }
        $1 != "" { printf "  %-11s %s, %s\n", ++n, $3, ($1 in ms ? ms[$1] " ms" : "no answer") }'
    rm -f "$_spf"
    echo
    echo "Cloudflare is the fastest by far, and auto uses it.  The others are only a backup"
    echo "for networks where Cloudflare is blocked, like in Russia.  Most are small volunteer"
    echo "servers and measure well below your real speed."
    echo
    echo "Choose with: sh $(self_path) speed-server auto, cloudflare, a number from the list,"
    echo "or the URL of your own LibreSpeed server."
}

# speed_server_set CHOICE: save auto, cloudflare, a list number, or a URL
speed_server_set() {
    case "$1" in
        auto|cloudflare) _new=$1 ;;
        http://*|https://*)
            case "$1" in *[!A-Za-z0-9._:/~%-]*) error_exit "That doesn't look like a server URL." ;; esac
            _new=${1%/}
            # Your own server: find its garbage.php, there or under backend/
            if [ -z "$(speed_libre_get "$_new" 1)" ]; then
                if speed_libre_check "$_new"; then :
                elif speed_libre_check "$_new/backend"; then _new="$_new/backend"
                else error_exit "No LibreSpeed server answered at $_new (looked for garbage.php there and under backend/)."
                fi
            fi ;;
        *[!0-9]*|'') error_exit "Choose auto, cloudflare, a number from the list (speed-server shows it), or a server URL." ;;
        *)
            _new=$(printf '%s\n' "$SPEED_LIBRE" | awk -F'|' -v n="$1" '$1 != "" && ++c == n { print $1 }')
            [ -n "$_new" ] || error_exit "There's no server $1 in the list.  Run speed-server to see it." ;;
    esac
    mkdir -p "$(dirname "$SPEED_CHOICE")" 2>/dev/null
    echo "$_new" > "$SPEED_CHOICE" || error_exit "Couldn't save the choice."
    if [ "$JSON" = 1 ]; then
        printf '{"choice":%s,"name":%s}\n' "$(js "$_new")" "$(js "$(speed_choice_label "$_new")")"
    else
        success "Speed test server: $(speed_choice_label "$_new")"
    fi
}

# === Updates ===
# The script runs either from inside the TV app or on its own (copied to the
# TV by hand).  The app updates as a whole, by installing the release's IPK
# the same way the Homebrew Channel does.  The plain script replaces itself
# with the release's copy.  Either way the download is checked against the
# release's SHA-256 first.

# === Network details, live traffic and the connection check ===
# For the app's Network tab, and over SSH: netinfo, traffic, netcheck.

# The interface they look at: eth0, else whatever the default route uses
net_iface() {
    if [ -e "$NET/eth0" ]; then echo eth0; else def_iface; fi
}
# net_gw IF: IF's router, from the routing table (else webOS's own record)
net_gw() {
    _ng=$(ip route 2>/dev/null | awk -v d="$1" '/^default via/ { for (i = 2; i < NF; i++) if ($i == "dev" && $(i + 1) == d) { print $3; exit } }')
    [ -n "$_ng" ] || _ng=$(drv_gateway "$1")
    echo "$_ng"
}
# net_cm IF: webOS's connection manager's details for IF's service
net_cm() {
    _ns=$(cm_service ethernet "$(sysval "$NET/$1/address")") || return 0
    connmanctl services "$_ns" 2>/dev/null
}
# net_dns IF: the DNS servers IF got, one a line.  The TV's resolv.conf
# only has its own local proxy (127.0.0.1), so the connection manager's
# list comes first.
net_dns() {
    _nd=$(net_cm "$1" | sed -n 's/^ *Nameservers = \[ *\(.*[^ ]\) *\]$/\1/p' | head -n 1 | tr ',' ' ')
    if [ -z "$_nd" ]; then
        _nd=$(awk '$1 == "nameserver" && $2 !~ /^(127\.|::1$)/ { print $2 }' "${LGU2E_ROOT}/etc/resolv.conf" 2>/dev/null)
    fi
    for _n in $_nd; do echo "$_n"; done
}
# net_method IF: dhcp, manual (a fixed address) or nothing when unknown
net_method() {
    net_cm "$1" | sed -n 's/^ *IPv4 = \[ *Method=\([a-z]*\).*/\1/p' | head -n 1
}
net_ipv6() { ip -o -6 addr show dev "$1" scope global 2>/dev/null | awk '{ print $4 }'; }
# The time the TV started, in seconds since 1970
boot_at() { awk -v now="$(date +%s)" '{ printf "%d", now - $1; exit }' /proc/uptime 2>/dev/null; }
# net_since: when eth0's cable link last came up, if it's up now: the last
# time the link log saw it come back, or the TV starting, whichever is later
net_since() {
    [ "$(sysval "$NET/$1/carrier")" = 1 ] || return 0
    _nb=$(boot_at)
    _nl=$(awk '$1 ~ /^[0-9]+$/ && $2 ~ /^(back|plugged|generic)$/ { t = $1 } END { print t + 0 }' "$LINK_LOG" 2>/dev/null)
    if [ -n "$_nl" ] && [ "${_nb:-0}" -lt "$_nl" ]; then echo "$_nl"; else echo "$_nb"; fi
}
# How many times the cable link dropped in the last SECONDS (not in standby)
link_drops() {
    [ -s "$LINK_LOG" ] || { echo 0; return 0; }
    awk -v since=$(( $(date +%s) - $1 )) '$2 == "lost" && $1 >= since { c++ } END { print c + 0 }' "$LINK_LOG"
}
# A byte count for people: 1.2 GB, 340 MB, 12 KB
human_bytes() {
    awk -v b="$1" 'BEGIN { if (b >= 1e9) printf "%.1f GB", b / 1e9; else if (b >= 1e6) printf "%.0f MB", b / 1e6; else printf "%.0f KB", b / 1e3 }'
}
# A number for JSON, 0 when the file isn't there
stat_n() { _sv=$(sysval "$NET/$1/statistics/$2"); case "$_sv" in ''|*[!0-9]*) echo 0 ;; *) echo "$_sv" ;; esac; }

net_info() {
    _ni=$(net_iface)
    [ -n "$_ni" ] && [ -e "$NET/$_ni" ] || error_exit "No eth0, and no connection to look at."
    _nip=$(iface_ipv4 "$_ni")
    _ngw=$(net_gw "$_ni")
    _ndns=$(net_dns "$_ni")
    _nv6=$(net_ipv6 "$_ni")
    _nmtu=$(sysval "$NET/$_ni/mtu")
    _nmeth=$(net_method "$_ni")
    _nsince=$(net_since "$_ni")
    _ncc=$(sysval "$NET/$_ni/carrier_changes")
    _nd1=$(link_drops 86400)
    _nd7=$(link_drops 604800)
    _nee=""
    [ "$_ni" = eth0 ] && _nee=$(eee_state)
    if [ "$JSON" = 1 ]; then
        _nsp=$(sysval "$NET/$_ni/speed"); case "$_nsp" in ''|-1|*[!0-9]*) _nsp=0 ;; esac
        printf '{"interface":%s,"mac":%s,"ipv4":%s,"gateway":%s,"dns":%s,"ipv6":%s,"mtu":%s,"method":%s,"speed":%s,"duplex":%s,"defaultRoute":%s,' \
            "$(js "$_ni")" "$(js "$(nic_mac "$_ni")")" "$(js "$_nip")" "$(js "$_ngw")" "$(jarr "$_ndns")" "$(jarr "$_nv6")" \
            "$(jn "$_nmtu")" "$(js "$_nmeth")" "$_nsp" "$(js "$(nic_duplex "$_ni")")" "$(js "$(def_iface)")"
        printf '"health":{"carrier":%s,"upSince":%s,"bootAt":%s,"carrierChanges":%s,"dropsDay":%s,"dropsWeek":%s,"eee":%s,' \
            "$(jb "$([ "$(sysval "$NET/$_ni/carrier")" = 1 ] && echo 1)")" "$(jn "$_nsince")" "$(jn "$(boot_at)")" "$(jn "$_ncc")" "$_nd1" "$_nd7" "$(js "$_nee")"
        printf '"rxPackets":%s,"txPackets":%s,"rxErrors":%s,"txErrors":%s,"rxDropped":%s,"txDropped":%s,"rxCrc":%s,"rxBytes":%s,"txBytes":%s}}\n' \
            "$(stat_n "$_ni" rx_packets)" "$(stat_n "$_ni" tx_packets)" "$(stat_n "$_ni" rx_errors)" "$(stat_n "$_ni" tx_errors)" \
            "$(stat_n "$_ni" rx_dropped)" "$(stat_n "$_ni" tx_dropped)" "$(stat_n "$_ni" rx_crc_errors)" \
            "$(stat_n "$_ni" rx_bytes)" "$(stat_n "$_ni" tx_bytes)"
        return 0
    fi
    echo "Network details for $_ni"
    echo "  MAC address:  $(nic_mac "$_ni")"
    echo "  IPv4:         ${_nip:-none}${_nmeth:+ ($_nmeth)}"
    echo "  Router:       ${_ngw:-none}"
    echo "  DNS:          $(printf '%s' "${_ndns:-none}" | tr '\n' ' ' | sed 's/ /, /g')"
    echo "  IPv6:         $(printf '%s' "${_nv6:-none}" | tr '\n' ' ' | sed 's/ /, /g')"
    echo "  MTU:          ${_nmtu:-?}"
    echo "  Traffic goes: $(def_iface | grep . || echo nowhere)"
    echo "Link health"
    if [ -n "$_nsince" ]; then
        echo "  Link up:      since $(date -d "@$_nsince" '+%Y-%m-%d %H:%M' 2>/dev/null || echo "$_nsince")"
    else
        echo "  Link up:      no, no cable link"
    fi
    echo "  Drops:        $_nd1 in the last day, $_nd7 in the last week"
    echo "  Errors:       $(stat_n "$_ni" rx_errors) in, $(stat_n "$_ni" tx_errors) out ($(stat_n "$_ni" rx_crc_errors) bad checksums)"
    echo "  Dropped:      $(stat_n "$_ni" rx_dropped) in, $(stat_n "$_ni" tx_dropped) out"
    echo "  Packets:      $(stat_n "$_ni" rx_packets) in, $(stat_n "$_ni" tx_packets) out"
    [ -n "$_nee" ] && echo "  EEE:          $_nee"
    return 0
}

# The interfaces worth watching: Ethernet, Wi-Fi and USB ones with a link
traffic_ifaces() {
    for _p in "$NET"/*; do
        _n=${_p##*/}
        case "$_n" in eth*|wlan*|usb*) ;; *) continue ;; esac
        [ -e "$_p" ] && [ "$(sysval "$_p/carrier")" = 1 ] && echo "$_n"
    done
    return 0
}
# Bytes in and out for each interface, a second apart, as Mbit/s
traffic() {
    _tl=$(traffic_ifaces)
    [ -n "$_tl" ] || error_exit "No network connection is up."
    _ts=${LGU2E_TRAFFIC_SECS:-1}
    _t1=""
    for _n in $_tl; do _t1="$_t1 $_n $(stat_n "$_n" rx_bytes) $(stat_n "$_n" tx_bytes)"; done
    sleep "$_ts"
    _t2=""
    for _n in $_tl; do _t2="$_t2 $_n $(stat_n "$_n" rx_bytes) $(stat_n "$_n" tx_bytes)"; done
    _tr=$(def_iface)
    echo "$_t1" "|" "$_t2" | awk -v s="$_ts" -v j="$JSON" -v r="$_tr" '
        function h(b) { return b >= 1e9 ? sprintf("%.1f GB", b / 1e9) : (b >= 1e6 ? sprintf("%.0f MB", b / 1e6) : sprintf("%.0f KB", b / 1e3)) }
        { second = 0; c = 0
          for (i = 1; i <= NF; i++) {
            if ($i == "|") { second = 1; continue }
            if (!second) { n[++c] = $i; a[$i] = $(i + 1); b[$i] = $(i + 2); i += 2 }
            else { rx[$i] = $(i + 1); tx[$i] = $(i + 2); i += 2 } } }
        END {
            if (j == 1) printf "{\"secs\":%s,\"defaultRoute\":\"%s\",\"interfaces\":[", s, r
            for (k = 1; k <= c; k++) {
                m = n[k]; d = rx[m] - a[m]; u = tx[m] - b[m]; if (d < 0) d = 0; if (u < 0) u = 0
                dm = d * 8 / s / 1e6; um = u * 8 / s / 1e6
                if (j == 1) printf "%s{\"name\":\"%s\",\"rxMbps\":%.2f,\"txMbps\":%.2f,\"rxBytes\":%.0f,\"txBytes\":%.0f}", (k > 1 ? "," : ""), m, dm, um, rx[m], tx[m]
                else printf "%-6s %7.2f Mbit/s down, %7.2f up   (%s down, %s up since boot)%s\n", m, dm, um, h(rx[m]), h(tx[m]), (m == r ? "  <- traffic goes here" : "")
            }
            if (j == 1) printf "]}\n"
        }'
}

# One step of the connection check: id, result (ok, fail, warn or skip),
# what it found (an address, a speed, a list) and a time in ms.  Plain
# values, so the app can say each in its own language.
net_step() {
    _cs="$_cs$1	$2	${3:--}	${4:--}
"
}
# Round a time in ms: under 1 is 0.x, else a whole number
net_ms() { awk -v v="$1" 'BEGIN { if (v == "") exit; if (v < 1) printf "%.1f", v; else printf "%.0f", v }'; }
net_check() {
    _cs=""
    _ci=eth0
    _cskip=""
    if [ ! -e "$NET/$_ci" ]; then
        net_step cable fail
        _cskip=1
    elif [ "$(sysval "$NET/$_ci/carrier")" = 1 ]; then
        _csp=$(sysval "$NET/$_ci/speed"); case "$_csp" in ''|-1|*[!0-9]*) _csp="" ;; esac
        net_step cable ok "$_csp"
    else
        net_step cable fail
        _cskip=1
    fi
    if [ -n "$_cskip" ]; then
        net_step address skip
    else
        _cip=$(iface_ipv4 "$_ci")
        case "$_cip" in
            '') net_step address fail; _cskip=1 ;;
            169.254.*) net_step address fail "${_cip%/*}"; _cskip=1 ;;
            *) net_step address ok "${_cip%/*}" ;;
        esac
    fi
    if [ -n "$_cskip" ]; then
        net_step router skip; net_step dns skip; net_step internet skip
    else
        _cgw=$(net_gw "$_ci")
        if [ -z "$_cgw" ]; then
            net_step router fail
        else
            _cms=$(ping -c 2 -W 2 "$_cgw" 2>/dev/null | sed -n 's/.*time=\([0-9.]*\) *ms.*/\1/p' | sort -n | head -n 1)
            if [ -n "$_cms" ] || ping -c 1 -W 2 "$_cgw" >/dev/null 2>&1 || drv_neigh_ok "$_ci" "$_cgw"; then
                net_step router ok "$_cgw" "$(net_ms "$_cms")"
            else
                net_step router fail "$_cgw"
            fi
        fi
        # An IPv4 address if there's one (glibc's getent), else any
        _cres=""
        if command -v getent >/dev/null 2>&1; then
            _cres=$(timeout 6 getent ahostsv4 "$NET_CHECK_NAME" 2>/dev/null | awk '{ print $1; exit }')
            [ -n "$_cres" ] || _cres=$(timeout 6 getent hosts "$NET_CHECK_NAME" 2>/dev/null | awk '{ print $1; exit }')
        else
            _cres=$(timeout 6 nslookup "$NET_CHECK_NAME" 2>/dev/null | awk '/^Name:/ { n = 1; next } n && /^Address/ { sub(/^Address[^:]*: */, ""); print $1; exit }')
        fi
        if [ -n "$_cres" ]; then
            net_step dns ok "$_cres"
        else
            net_step dns fail "$(net_dns "$_ci" | tr '\n' ' ' | sed 's/ $//; s/ /,/g')"
        fi
        _cnet=$(curl -s -o /dev/null --max-time 6 -w '%{http_code} %{time_total}' "$NET_CHECK_URL" 2>/dev/null)
        case "$_cnet" in
            204*) ;;
            *) _cnet=$(curl -s -o /dev/null --max-time 6 -w '%{http_code} %{time_total}' "$SPEED_URL/__down?bytes=0" 2>/dev/null)
               case "$_cnet" in 200*) ;; *) _cnet="" ;; esac ;;
        esac
        if [ -n "$_cnet" ]; then
            net_step internet ok "" "$(net_ms "$(echo "$_cnet" | awk '{ print $2 * 1000 }')")"
        else
            net_step internet fail
        fi
    fi
    _cr=$(def_iface)
    if [ "$_cr" = "$_ci" ]; then net_step route ok "$_ci"
    elif [ -n "$_cr" ]; then net_step route warn "$_cr"
    else net_step route fail
    fi
    if [ "$(hook_state)" = enabled ]; then
        if [ "$(hook_setting BLOCK_UPDATES)" = 1 ]; then
            _cg=$(upd_gaps | tr ' ' '\n' | grep -vx phone | tr '\n' ' ' | sed 's/ *$//')
            if [ -z "$_cg" ]; then net_step updates ok; else net_step updates fail "$(echo "$_cg" | tr ' ' ',')"; fi
        fi
        if [ "$BLOCK_PHONE" = 1 ]; then
            case "$(phone_state)" in
                blocked|other) net_step phone ok ;;
                next) net_step phone warn ;;
                open) net_step phone fail ;;
            esac
        fi
        if [ "$(hook_setting BLOCK_RS)" = 1 ]; then
            _cg=$(rs_gaps)
            if [ -z "$_cg" ]; then net_step remote ok; else net_step remote fail "$(echo "$_cg" | tr ' ' ',')"; fi
        fi
    fi
    if [ "$JSON" = 1 ]; then
        printf '{"steps":['
        _cf=1
        printf '%s' "$_cs" | while IFS='	' read -r _sid _sok _sv _sms; do
            [ -n "$_sid" ] || continue
            [ "$_cf" = 1 ] || printf ','
            _cf=0
            [ "$_sv" = - ] && _sv=""
            [ "$_sms" = - ] && _sms=""
            printf '{"id":%s,"result":%s,"value":%s,"ms":%s}' "$(js "$_sid")" "$(js "$_sok")" "$(js "$_sv")" "$(jn "$_sms")"
        done
        printf ']}\n'
        return 0
    fi
    echo "Connection check"
    printf '%s' "$_cs" | while IFS='	' read -r _sid _sok _sv _sms; do
        [ -n "$_sid" ] || continue
        [ "$_sv" = - ] && _sv=""
        [ "$_sms" = - ] && _sms=""
        case "$_sid.$_sok" in
            cable.ok) _st="Cable link${_sv:+: $_sv Mbit/s}" ;;
            cable.fail) _st="No cable link: check the cable at both ends, or try another router port" ;;
            address.ok) _st="Address: $_sv" ;;
            address.fail) _st="No address from the router${_sv:+ (only a self-made $_sv)}: its DHCP didn't answer" ;;
            router.ok) _st="Router $_sv answers${_sms:+, $_sms ms}" ;;
            router.fail) if [ -n "$_sv" ]; then _st="Router $_sv doesn't answer"; else _st="No router (gateway) for eth0"; fi ;;
            dns.ok) _st="DNS: $NET_CHECK_NAME is $_sv" ;;
            dns.fail) _st="Names don't resolve (DNS: ${_sv:-none})" ;;
            internet.ok) _st="Internet works${_sms:+, $_sms ms}" ;;
            internet.fail) _st="Couldn't reach Google or Cloudflare" ;;
            route.ok) _st="Traffic goes out $_sv" ;;
            route.warn) _st="Traffic goes out $_sv, not eth0" ;;
            route.fail) _st="There's no default route" ;;
            updates.ok) _st="LG's update servers are blocked" ;;
            updates.fail) _st="The update block has gaps: $_sv" ;;
            phone.ok) _st="Phone apps can't start an update" ;;
            phone.warn) _st="Phone apps are blocked from the next TV start" ;;
            phone.fail) _st="Phone apps can still start an update" ;;
            remote.ok) _st="LG Remote Support is blocked" ;;
            remote.fail) _st="The Remote Support block has gaps: $_sv" ;;
            *.skip) _st="$_sid: skipped" ;;
            *) _st="$_sid $_sok $_sv" ;;
        esac
        case "$_sok" in
            ok) log "$GREEN" "  ok    $_st" ;;
            warn) log "$YELLOW" "  warn  $_st" ;;
            skip) echo "  -     $_st" ;;
            *) log "$RED" "  FAIL  $_st" ;;
        esac
    done
    return 0
}

# app or script
install_kind() {
    case "$(self_path)" in */usr/palm/applications/"$APP_ID"/*) echo app ;; *) echo script ;; esac
}

current_version() {
    _cv=""
    if [ "$(install_kind)" = app ]; then
        _ad=$(self_path); _ad=${_ad%/assets/*}
        _cv=$(json_get version "$_ad/appinfo.json")
    fi
    echo "${_cv:-$VERSION}"
}

# ver_gt A B: A is newer than B (1.2 and 1.2.0 are the same)
ver_gt() {
    awk -v a="$1" -v b="$2" 'BEGIN {
        n = split(a, x, "."); m = split(b, y, ".")
        for (i = 1; i <= 3; i++) { p = x[i] + 0; q = y[i] + 0; if (p != q) exit !(p > q) }
        exit 1 }'
}

# Does the Homebrew Channel know our repo?  Then it offers app updates
# itself, and that's the normal way to get them.
from_homebrew() {
    grep -qF "${REPO_URL#https://}" "$HBC_STORAGE"/*.ldb "$HBC_STORAGE"/*.log 2>/dev/null
}

# Fetch the latest release's manifest into LATEST_*; fails quietly
latest_release() {
    _mf="$RUN_DIR/lg-usb-2-eth0.manifest"
    mkdir -p "$RUN_DIR" 2>/dev/null
    fetch "$_mf" "$RELEASES/latest/download/$APP_ID.manifest.json" >/dev/null 2>&1 || { rm -f "$_mf"; return 1; }
    LATEST_VERSION=$(json_get version "$_mf")
    LATEST_IPK=$(json_get ipkUrl "$_mf")
    LATEST_SHA=$(json_get sha256 "$_mf")
    LATEST_SIZE=$(sed -n 's/.*"ipkSize"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p' "$_mf" | head -n 1)
    rm -f "$_mf"
    # Only digits and dots: the version goes into the update's install job
    case "$LATEST_VERSION" in ''|*[!0-9.]*|.*|*.|*..*) return 1 ;; *.*) ;; *) return 1 ;; esac
    return 0
}

file_sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

# release_sums: download this release's SHA256SUMS and check its signature
# against RELEASE_PUBKEY, into $RELEASE_SUMS.  Stops the update if anything
# doesn't check out.  sums_get NAME then gives that file's checksum.
RELEASE_SUMS="$RUN_DIR/lg-usb-2-eth0-update.sums"
release_sums() {
    command -v openssl >/dev/null 2>&1 || error_exit "Updating needs openssl to check the release's signature, and this TV doesn't have it.  Update from the Homebrew Channel instead.  Nothing changed."
    _rk="$RUN_DIR/lg-usb-2-eth0-release.pub"
    _ru="$RELEASES/download/v$LATEST_VERSION"
    if ! fetch "$RELEASE_SUMS" "$_ru/SHA256SUMS" || ! fetch "$RELEASE_SUMS.sig" "$_ru/SHA256SUMS.sig"; then
        rm -f "$RELEASE_SUMS" "$RELEASE_SUMS.sig"
        error_exit "Couldn't download $LATEST_VERSION's checksums and their signature.  A release is signed a few minutes after it comes out, so try again shortly.  Nothing changed."
    fi
    # Either key's signature will do: the main one, or the backup
    _rok=""
    for _rn in 1 2; do
        if [ -n "${LGU2E_RELEASE_PUBKEY:-}" ]; then
            # shellcheck disable=SC2086 # a list of files
            set -- $LGU2E_RELEASE_PUBKEY
            [ "$_rn" = 2 ] && { [ $# -ge 2 ] || continue; shift; }
            cp "$1" "$_rk" || continue
        elif [ "$_rn" = 1 ]; then printf '%s\n' "$RELEASE_PUBKEY" > "$_rk"
        else printf '%s\n' "$RELEASE_PUBKEY_BACKUP" > "$_rk"
        fi
        openssl dgst -sha256 -verify "$_rk" -signature "$RELEASE_SUMS.sig" "$RELEASE_SUMS" > /dev/null 2>&1 && { _rok=1; break; }
    done
    if [ -z "$_rok" ]; then
        rm -f "$RELEASE_SUMS" "$RELEASE_SUMS.sig" "$_rk"
        error_exit "$LATEST_VERSION's signature doesn't match the keys built into LG-USB-2-ETH0, so it wasn't installed.  Nothing changed."
    fi
    rm -f "$RELEASE_SUMS.sig" "$_rk"
}
sums_get() { awk -v n="$1" '$2 == n || $2 == "*" n { print $1; exit }' "$RELEASE_SUMS" 2>/dev/null; }

update_check() {
    _kind=$(install_kind)
    _cur=$(current_version)
    _src=sideloaded
    from_homebrew && _src=homebrew
    if ! latest_release; then
        if [ "$JSON" = 1 ]; then
            printf '{"current":%s,"latest":null,"newer":false,"kind":%s,"source":%s,"error":%s}\n' \
                "$(js "$_cur")" "$(js "$_kind")" "$(js "$_src")" "$(js "Couldn't check $RELEASES")"
        else
            warn "Couldn't check for updates ($RELEASES).  Is the TV online?"
        fi
        return 1
    fi
    _newer=0
    ver_gt "$LATEST_VERSION" "$_cur" && _newer=1
    if [ "$JSON" = 1 ]; then
        printf '{"current":%s,"latest":%s,"newer":%s,"kind":%s,"source":%s,"notes":%s}\n' \
            "$(js "$_cur")" "$(js "$LATEST_VERSION")" "$(jb "$_newer")" "$(js "$_kind")" "$(js "$_src")" \
            "$(js "$RELEASES/tag/v$LATEST_VERSION")"
        return 0
    fi
    if [ "$_newer" = 1 ]; then
        info "Version $LATEST_VERSION is out (you have $_cur).  What's new: $RELEASES/tag/v$LATEST_VERSION"
        if [ "$_kind" = app ] && [ "$_src" = homebrew ]; then
            echo "The Homebrew Channel will offer it, since you added its repo ($REPO_URL)."
        fi
    else
        success "Up to date ($_cur)."
    fi
    return 0
}

update_now() {
    update_check || return 1
    ver_gt "$LATEST_VERSION" "$(current_version)" || return 0
    command -v sha256sum >/dev/null 2>&1 || error_exit "sha256sum is missing, so the download can't be checked.  Nothing changed."
    # The checksum comes from the same place as the download, so the
    # connection itself has to be checked: busybox wget may not check
    # certificates, and curl does
    command -v curl >/dev/null 2>&1 || error_exit "Updating needs curl, which checks GitHub's certificate, and this TV doesn't have it.  Update from the Homebrew Channel instead.  Nothing changed."
    confirm "Update to $LATEST_VERSION?" || { echo "Cancelled.  Nothing changed."; return 1; }
    if [ "$(install_kind)" = app ]; then
        update_app
    else
        update_script
    fi
}

# Install the release's IPK.  This replaces the app (and this script inside
# it) and closes the app, so the install runs from a separate job that
# waits for the new version and then opens the app again.
update_app() {
    case "$LATEST_SHA" in *[!0-9a-f]*|'') error_exit "The release has no checksum for the app.  Nothing changed." ;; esac
    # Only this release's own IPK on GitHub, with nothing a shell would read
    case "$LATEST_IPK" in "$RELEASES/download/v$LATEST_VERSION/"*.ipk) ;; *) error_exit "Unexpected download link in the release: $LATEST_IPK" ;; esac
    case "$LATEST_IPK" in *[!A-Za-z0-9._/:-]*) error_exit "Unexpected download link in the release: $LATEST_IPK" ;; esac
    # webOS 26's installer can't read the IPK from /tmp, so it goes where
    # the developer tools put theirs, when the TV has that folder.  That
    # folder is writable by every app, so in a folder of its own inside it.
    _ipkd=$RUN_DIR
    [ -d "${LGU2E_ROOT}/media/developer/temp" ] && _ipkd="${LGU2E_ROOT}/media/developer/temp/lg-usb-2-eth0"
    private_dir "$_ipkd" || error_exit "Could not make a private folder for the download ($_ipkd).  Nothing changed."
    # The manifest's checksum has to match the signed one
    release_sums
    _signed=$(sums_get "${LATEST_IPK##*/}")
    rm -f "$RELEASE_SUMS"
    [ -n "$_signed" ] && [ "$_signed" = "$LATEST_SHA" ] || error_exit "The app's checksum isn't in $LATEST_VERSION's signed checksums.  Nothing changed."
    _ipk="$_ipkd/lg-usb-2-eth0-update.ipk"
    info "Downloading $LATEST_IPK"
    fetch "$_ipk.part" "$LATEST_IPK" || { rm -f "$_ipk.part"; error_exit "Download failed.  Nothing changed."; }
    _got=$(file_sha "$_ipk.part")
    if [ "$_got" != "$LATEST_SHA" ]; then
        rm -f "$_ipk.part"
        error_exit "Checksum mismatch (got $_got, expected $LATEST_SHA).  The file was deleted and nothing changed."
    fi
    if [ -n "$LATEST_SIZE" ] && [ "$(wc -c < "$_ipk.part" | tr -d ' ')" != "$LATEST_SIZE" ]; then
        rm -f "$_ipk.part"
        error_exit "The download is the wrong size.  The file was deleted and nothing changed."
    fi
    mv -f "$_ipk.part" "$_ipk"
    # The boot hook is symlinked to this same path, so the reinstall below
    # points it at the new script; the job restarts the watcher on it (#102).
    _newself=$(self_path)
    _job="i=0
luna-send -n 1 luna://com.webos.appInstallService/dev/install '{\"id\":\"$APP_ID\",\"ipkUrl\":\"$_ipk\"}'
while [ \$i -lt 45 ]; do
    sleep 2
    luna-send -n 1 luna://com.webos.applicationManager/getAppInfo '{\"id\":\"$APP_ID\"}' | grep -q '\"version\": *\"$LATEST_VERSION\"' && break
    i=\$((i + 1))
done
rm -f '$_ipk'
if [ \$i -lt 45 ]; then
    echo 'Updated the app to $LATEST_VERSION.'
    luna-send -n 1 luna://com.webos.applicationManager/launch '{\"id\":\"$APP_ID\"}' >/dev/null
    [ -f '$_newself' ] && sh '$_newself' _restart-watcher >/dev/null 2>&1
else
    echo 'The app update to $LATEST_VERSION did not finish.  The current version stays installed.'
fi"
    {
        echo "=== $(date) update to $LATEST_VERSION ==="
    } >> "$LOG_FILE" 2>/dev/null
    if command -v setsid >/dev/null 2>&1; then
        setsid sh -c "$_job" >> "$LOG_FILE" 2>&1 < /dev/null &
    else
        nohup sh -c "$_job" >> "$LOG_FILE" 2>&1 < /dev/null &
    fi
    success "Checked the download.  Installing $LATEST_VERSION now: the app closes and opens again by itself."
}

# Replace this script (and the boot hook's copy) with the release's copy
update_script() {
    _self=$(self_path)
    _new="$RUN_DIR/lg-usb-2-eth0-update.sh"
    _url="$RELEASES/download/v$LATEST_VERSION"
    info "Downloading $_url/LG-USB-2-ETH0.sh"
    release_sums
    if ! fetch "$_new" "$_url/LG-USB-2-ETH0.sh"; then
        rm -f "$_new" "$RELEASE_SUMS"
        error_exit "Download failed.  Nothing changed."
    fi
    _want=$(sums_get LG-USB-2-ETH0.sh)
    _got=$(file_sha "$_new")
    rm -f "$RELEASE_SUMS"
    if [ -z "$_want" ] || [ "$_got" != "$_want" ]; then
        rm -f "$_new"
        error_exit "Checksum mismatch (got $_got, expected ${_want:-nothing}).  The file was deleted and nothing changed."
    fi
    sh -n "$_new" 2>/dev/null || { rm -f "$_new"; error_exit "The download isn't a valid script.  Nothing changed."; }
    # The boot hook may point at a copy in $SCRIPT_HOME; keep that current too
    _hooked=$(readlink -f "$HOOK" 2>/dev/null)
    for _dst in "$_self" "$_hooked"; do
        if [ -z "$_dst" ] || [ ! -f "$_dst" ]; then continue; fi
        case "$_dst" in */usr/palm/applications/*) continue ;; esac
        { cp -f "$_new" "$_dst.new" && chmod 755 "$_dst.new" && mv -f "$_dst.new" "$_dst"; } \
            || { rm -f "$_new" "$_dst.new"; error_exit "Couldn't write $_dst."; }
    done
    rm -f "$_new"
    # Restart the background watcher so the new code runs now, not at the next
    # reboot: the running job is still the old script until this (#102).
    # load_settings first, since the update command doesn't, so start_watcher
    # sees the real WATCH/DRIVER/... and doesn't skip the restart.
    load_settings
    start_watcher full
    success "Updated to $LATEST_VERSION.  Your settings are unchanged, and the background job is now running the new version."
}

# The last speed test as a line for the report, or nothing
speed_summary() {
    _d=$(speed_get down); _u=$(speed_get up)
    [ -n "$_d$_u" ] || return 0
    echo "${_d:-?} down / ${_u:-?} up Mbit/s, $(speed_get ping) ms, over $(speed_get iface)$(speed_get server | sed "s/^./ to &/") (speedtest)"
}

mask_mac() { echo "$1" | sed 's/^\(..:..:..\):.*/\1:xx:xx:xx/'; }

# Short, paste-ready report for GitHub issues. MAC addresses are masked.
show_report() {
    tv_info
    echo '```'
    echo "LG-USB-2-ETH0 v$VERSION report"
    echo "Model:   ${TV_MODEL:-unknown}"
    echo "webOS:   $WEBOS_NAME (${WEBOS_RELEASE:-unknown}), firmware ${FIRMWARE:-unknown}"
    echo "Kernel:  $(uname -r) ($(uname -m))"
    sig_enforced && echo "Module signing: enforced (only LG-signed drivers load)"
    # The chip, and the USB network drivers built into the kernel (they have
    # no .ko file, so they only show up in modules.builtin)
    _soc=$(tv_soc)
    [ -n "$_soc" ] && echo "Chip:    $_soc"
    _bi=$(grep -E '/net/usb/' "$(mod_dir)/modules.builtin" 2>/dev/null | sed 's#.*/##; s#\.ko$##' | tr '\n' ' ')
    echo "Built in: ${_bi:-unknown}"
    drvtest_settle
    [ -f "$DRVTEST_FILE" ] && echo "Driver test: $(drvtest_get result) (experimental/$(drvtest_get folder))"
    _h=$(hook_state)
    if [ "$_h" = enabled ]; then
        _h="$_h, wait $(hook_setting WAIT_SECS)s"
        [ -n "$(hook_setting PIN_MAC)" ] && _h="$_h, pinned MAC"
        [ -n "$(hook_setting MODULE)" ] && _h="$_h, module $(basename "$(hook_setting MODULE)")"
        [ "$(hook_setting WATCH)" = 1 ] && _h="$_h, watch"
        [ "$(hook_setting WIFI_FALLBACK)" = 1 ] && _h="$_h, wifi-fallback"
        [ "$(hook_setting WIFI_WAKE)" = 1 ] && _h="$_h, wifi-wake"
        [ "$(hook_setting BLOCK_UPDATES)" = 1 ] && _h="$_h, block-updates"
        [ "$(hook_setting BLOCK_PHONE)" = 0 ] && _h="$_h, no-block-phone-updates"
        [ "$(hook_setting STOP_DL)" = 0 ] && _h="$_h, no-stop-downloads"
        [ "$(hook_setting IPV6_OFF)" = 1 ] && _h="$_h, ipv6-off"
        [ "$(hook_setting EEE_OFF)" = 1 ] && _h="$_h, eee-off"
        [ "$(hook_setting HIDE_WIRED_TOAST)" = 1 ] && _h="$_h, hide-wired-toast"
        [ "$(hook_setting BLOCK_RS)" = 1 ] && _h="$_h, block-remote-support"
        [ "$(hook_setting REALTEK_MODE)" = 0 ] && _h="$_h, no-realtek-mode"
        _hk=$(hook_setting KERNEL)
        [ -n "$_hk" ] && [ "$_hk" != "$(uname -r)" ] && _h="$_h, set up on kernel $_hk"
    fi
    echo "Hook:    $_h"
    echo "Interfaces:"
    for _rp in "$NET"/*; do
        _rn=${_rp##*/}
        # Hardware-backed ports, plus a built-in port some TVs register as
        # virtual (a UN7300's, parked as eth2 once the adapter is eth0)
        [ -e "$_rp/device" ] || is_builtin_nic "$_rn" || continue
        if is_wifi "$_rn"; then _rk=wifi
        elif is_usb_nic "$_rn"; then _rk=usb
        elif is_builtin_nic "$_rn"; then _rk=builtin
        else _rk=other
        fi
        _rd=$(nic_driver "$_rn")
        [ -n "$_rd" ] || [ -e "$_rp/device" ] || _rd=virtual
        _rl="  $_rn $_rk driver=$_rd mac=$(mask_mac "$(nic_mac "$_rn")") carrier=$(sysval "$_rp/carrier" 2>/dev/null || echo down)"
        _rs=$(sysval "$_rp/speed" 2>/dev/null)
        case "$_rs" in ''|-1|*[!0-9]*) ;; *) _rl="$_rl link=${_rs}M" ;; esac
        [ "$(nic_duplex "$_rn")" = half ] && _rl="$_rl half-duplex"
        # Its address, last number hidden: shows whether it has one from the router
        _ra=$(iface_ipv4 "$_rn")
        [ -n "$_ra" ] && _rl="$_rl ipv4=$(echo "${_ra%/*}" | sed 's/\.[0-9]*$/.x/')"
        if [ "$_rk" = usb ]; then
            _rl="$_rl id=$(sysval "$_rp/device/../idVendor"):$(sysval "$_rp/device/../idProduct") bus=$(speed_label "$(sysval "$_rp/device/../speed")")"
        fi
        echo "$_rl"
    done
    for _u in "$USB_DEVS"/*; do
        [ -r "$_u/idVendor" ] || continue
        _id="$(sysval "$_u/idVendor"):$(sysval "$_u/idProduct")"
        _chip=$(known_nic_id "$_id") || continue
        _has_net=0
        for _i in "$_u"/*:*/net/*; do [ -e "$_i" ] && _has_net=1; done
        [ "$_has_net" = 0 ] && echo "  no driver: $_id ($_chip)"
    done
    _wk=$(wake_path); echo "Wake over network: ${_wk%% *}"
    _list=""
    for _m in r8152 r8152_oot $(hook_setting DRIVER) ax88179_178a asix cdc_ether cdc_ncm smsc95xx lan78xx usbnet; do
        case " $_list " in *" $_m "*) continue ;; esac
        { [ -d "$SYS_MODULES/$_m" ] || [ -d "$USB_DRIVERS/$_m" ]; } && _list="$_list $_m"
    done
    # A driver built into the kernel may have no /sys/module folder (it still
    # has one under /sys/bus/usb/drivers), so also list the ones the USB
    # adapters are using right now.
    for _rp in "$NET"/*; do
        _rn=${_rp##*/}
        is_usb_nic "$_rn" || continue
        _m=$(nic_driver "$_rn")
        [ -n "$_m" ] || continue
        case " $_list " in *" $_m "*) ;; *) _list="$_list $_m" ;; esac
    done
    echo "Drivers loaded:${_list:- none}"
    [ -f "$REALTEK_STATE" ] && echo "Realtek mode: $(cat "$REALTEK_STATE" 2>/dev/null)"
    echo "Default route: $(def_iface)"
    _sp=$(speed_summary)
    [ -n "$_sp" ] && echo "Speed:   $_sp"
    _ee=$(eee_state)
    [ -n "$_ee" ] && echo "EEE:     $_ee"
    if [ "$(hook_setting BLOCK_UPDATES)" = 1 ]; then
        _rt=$(upd_stat_get tries); _rg=$(upd_gaps)
        _rs=$(upd_server_switch)
        _rf="stopped ${_rt:-0} tries by IP"
        fw_usable || _rf="no firewall on this kernel"
        echo "Update block: ${_rg:+missing $_rg, }$_rf, $(upd_stat_get cancelled | grep . || echo 0) downloads, phone apps $(phone_state | sed 's/^none$/not needed (no update calls on this TV)/')${_rs:+, updater server flag $_rs}"
    fi
    if [ "$(hook_setting BLOCK_RS)" = 1 ]; then
        _rr=$(rs_gaps)
        echo "Remote Support block: ${_rr:-in place}"
    fi
    _lt=$(links_text)
    if [ -n "$_lt" ]; then
        echo "Connection history:"
        echo "$_lt"
    fi
    echo '```'
}

# diagnose: one pass that gathers everything worth sharing when something is
# wrong, so a user can send it all at once instead of running commands by
# hand.  The full report, then the USB and Ethernet lines from the kernel log
# (MAC addresses hidden, as the driver test keeps them), then the step-by-step
# connection check.
diagnose() {
    show_report
    echo
    echo "Kernel log (USB and Ethernet):"
    echo '```'
    _dg=$(dmesg 2>/dev/null \
        | grep -iE 'r8152|usb|eth|cdc|ax88|asix|dm96|lan78|usbnet|aqc111|smsc|Link status|PAUSE|rx_|duplex|symbol|oops|bug|trace' \
        | tail -n 30 \
        | sed 's/\(\([0-9a-fA-F]\{2\}:\)\{3\}\)\([0-9a-fA-F]\{2\}:\)\{2\}[0-9a-fA-F]\{2\}/\1xx:xx:xx/g')
    if [ -n "$_dg" ]; then echo "$_dg"; else echo "(no USB or Ethernet lines, or the kernel log isn't readable here)"; fi
    echo '```'
    echo
    echo "Connection check:"
    echo '```'
    net_check
    echo '```'
}

main_menu() {
    if [ ! -t 0 ] && ! ( : < /dev/tty ) 2>/dev/null; then
        usage
        error_exit "No terminal for the menu. Give a command instead, for example 'install -y'."
    fi
    while true; do
        echo
        log "$CYAN" "=== LG-USB-2-ETH0 v$VERSION ==="
        echo "1) Install boot hook"
        echo "2) Uninstall boot hook"
        echo "3) Status and checks"
        echo "4) Swap the adapter in now"
        echo "5) Give eth0 back to the built-in port now"
        echo "6) Disable boot hook"
        echo "7) Enable boot hook"
        echo "8) Report for a GitHub issue"
        echo "s) Speed test"
        echo "u) Check for updates"
        # Only offered when a driver is known for this exact kernel and adapter
        _offer=$(driver_offer)
        case "$_offer" in
            available) echo "9) Get the faster driver for this TV" ;;
            replace) echo "9) Get the driver for the TV's new kernel" ;;
            newer) echo "9) Get the fixed build of the faster driver" ;;
        esac
        _xoffer=0
        if { [ "$_offer" = none ] || [ "$_offer" = wrong-kernel ]; } && experimental_driver "$(uname -r)" > /dev/null; then
            _xoffer=1
            echo "t) Test a new driver for this TV"
        fi
        echo "0) Exit"
        read_answer "Choose an option: " || exit 1
        case "$ANSWER" in
            1) install_fix ;;
            2) uninstall_fix ;;
            3) show_status ;;
            4) apply_now ;;
            5) revert_now ;;
            6) disable_fix ;;
            7) enable_fix ;;
            8) show_report ;;
            s|S) speed_test ;;
            u|U) update_now ;;
            9) if [ "$_offer" = available ] || [ "$_offer" = replace ] || [ "$_offer" = newer ]; then get_driver; else echo "Pick one of the numbers shown."; fi ;;
            t|T) if [ "$_xoffer" = 1 ]; then test_driver; else echo "Pick one of the numbers shown."; fi ;;
            0|q|Q) echo "Bye."; exit 0 ;;
            *) echo "Pick one of the numbers shown." ;;
        esac
        read_answer "Press Enter for the menu..." || exit 0
    done
}

# === Arguments ===
# Started by the Homebrew Channel at boot, through the hook symlink
private_dir "$RUN_DIR" || true
case "${0##*/}" in S01fix-eth) boot_main ;; esac

CMD=""
while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes) ASSUME_YES=1 ;;
        --now) APPLY_NOW=1 ;;
        --mac)
            shift
            PIN_MAC=$(echo "$1" | tr 'A-F' 'a-f'); SET_MAC=1
            echo "$PIN_MAC" | grep -Eq '^([0-9a-f]{2}:){5}[0-9a-f]{2}$' || error_exit "--mac needs a MAC like aa:bb:cc:dd:ee:ff" ;;
        --wait)
            shift
            WAIT_SECS=$1; SET_WAIT=1
            case "$WAIT_SECS" in ''|*[!0-9]*) error_exit "--wait needs a number of seconds" ;; esac ;;
        --module)
            shift
            MODULE=$1; SET_MODULE=1
            case "$MODULE" in /*.ko) ;; *) error_exit "--module needs the full path to a .ko file" ;; esac
            # It is written into a root boot script, so only allow plain path characters
            case "$MODULE" in *[!A-Za-z0-9._/-]*) error_exit "--module path may only use letters, digits, '.', '_', '-' and '/'" ;; esac ;;
        --watch) WATCH=1; SET_WATCH=1 ;;
        --no-watch) WATCH=0; SET_WATCH=1 ;;
        --wifi-fallback) WIFI_FALLBACK=1; SET_WIFI=1 ;;
        --no-wifi-fallback) WIFI_FALLBACK=0; SET_WIFI=1 ;;
        --wifi-wake) WIFI_WAKE=1; SET_WAKE=1 ;;
        --no-wifi-wake) WIFI_WAKE=0; SET_WAKE=1 ;;
        --block-updates) BLOCK_UPDATES=1; SET_BLOCK=1 ;;
        --no-block-updates) BLOCK_UPDATES=0; SET_BLOCK=1 ;;
        --ipv6-off) IPV6_OFF=1; SET_V6=1 ;;
        --no-ipv6-off) IPV6_OFF=0; SET_V6=1 ;;
        --eee-off) EEE_OFF=1; SET_EEE=1 ;;
        --no-eee-off) EEE_OFF=0; SET_EEE=1 ;;
        --hide-wired-toast) HIDE_WIRED_TOAST=1; SET_HWT=1 ;;
        --no-hide-wired-toast) HIDE_WIRED_TOAST=0; SET_HWT=1 ;;
        --block-remote-support) BLOCK_RS=1; SET_RS=1 ;;
        --no-block-remote-support) BLOCK_RS=0; SET_RS=1 ;;
        --block-phone-updates) BLOCK_PHONE=1; SET_PHONE=1 ;;
        --no-block-phone-updates) BLOCK_PHONE=0; SET_PHONE=1 ;;
        --stop-downloads) STOP_DL=1; SET_GUARD=1 ;;
        --no-stop-downloads) STOP_DL=0; SET_GUARD=1 ;;
        --realtek-mode) REALTEK_MODE=1; SET_RTK=1 ;;
        --no-realtek-mode) REALTEK_MODE=0; SET_RTK=1 ;;
        --no-module) MODULE=""; DRIVER=""; MODULE_SHA=""; SET_MODULE=1 ;;
        --file)
            shift
            DRIVER_FILE=$1
            [ -n "$DRIVER_FILE" ] || error_exit "--file needs the path to a downloaded driver module" ;;
        --no-mac) PIN_MAC=""; SET_MAC=1 ;;
        --json) JSON=1 ;;
        --phase) shift; PHASE=$1 ;;
        --check) CHECK_ONLY=1 ;;
        --last) LAST=1 ;;
        --no-wait) NO_WAIT=1 ;;
        --driver)
            shift
            DRIVER=$1; SET_MODULE=1
            case "$DRIVER" in ''|*[!A-Za-z0-9_]*) error_exit "--driver needs a driver name like r8152_oot" ;; esac ;;
        -h|--help|help) usage; exit 0 ;;
        -V|--version|version) echo "LG-USB-2-ETH0 v$VERSION"; exit 0 ;;
        install|uninstall|enable|disable|apply|revert|reset|status|doctor|report|diagnose|get-driver|test-driver|speedtest|speed-server|netinfo|traffic|netcheck|update|app-access|_restart-watcher) CMD=$1 ;;
        *)
            # speed-server's choice
            if [ "$CMD" = speed-server ] && [ -z "$SERVER_ARG" ]; then SERVER_ARG=$1
            else usage; error_exit "Unknown option: $1"; fi ;;
    esac
    shift
done

app_lang_sync
case "$CMD" in status|doctor|report|diagnose|netcheck) load_settings ;; esac
case "$CMD" in
    install) install_fix ;;
    uninstall) uninstall_fix ;;
    enable) enable_fix ;;
    disable) disable_fix ;;
    apply) apply_now ;;
    revert|reset) revert_now ;;
    status|doctor) if [ "$JSON" = 1 ]; then show_json; else show_status; fi ;;
    report) show_report ;;
    diagnose) diagnose ;;
    get-driver) get_driver ;;
    test-driver) test_driver ;;
    speedtest) speed_test ;;
    speed-server) speed_server ;;
    netinfo) net_info ;;
    traffic) traffic ;;
    netcheck) net_check ;;
    update) if [ "$CHECK_ONLY" = 1 ]; then update_check; else update_now; fi ;;
    # Internal: after an app update the boot hook already points at the new
    # script (it's symlinked), so just stop the old watcher and start a fresh
    # one on the new code, without a reboot (#102).  Used by update_app.
    _restart-watcher) load_settings; start_watcher full ;;
    app-access) app_access ;;
    "") main_menu ;;
esac
