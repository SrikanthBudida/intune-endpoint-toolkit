#!/bin/bash
# macOS device health check — run locally or as an Intune shell script.
# Usage: sudo ./device-health.sh [--json]
# Checks: OS version, FileVault, firewall, Gatekeeper, SIP, pending updates, uptime.

set -u
JSON=false
[ "${1:-}" = "--json" ] && JSON=true

os_version=$(sw_vers -productVersion 2>/dev/null || echo "unknown")
filevault=$(fdesetup status 2>/dev/null | grep -q "FileVault is On" && echo "on" || echo "off")
firewall=$(/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate 2>/dev/null | grep -qi "enabled" && echo "on" || echo "off")
gatekeeper=$(spctl --status 2>/dev/null | grep -q "assessments enabled" && echo "on" || echo "off")
sip=$(csrutil status 2>/dev/null | grep -q "enabled" && echo "on" || echo "off")
boot_epoch=$(sysctl -n kern.boottime 2>/dev/null | sed -E 's/.*sec = ([0-9]+).*/\1/')
uptime_days=$(( ( $(date +%s) - ${boot_epoch:-$(date +%s)} ) / 86400 ))
# softwareupdate -l can take a while; count lines starting with "* Label"
pending_updates=$(softwareupdate -l 2>/dev/null | grep -c "^\* Label" || true)

score=100
[ "$filevault" = "off" ] && score=$((score - 30))
[ "$firewall" = "off" ] && score=$((score - 15))
[ "$gatekeeper" = "off" ] && score=$((score - 15))
[ "$sip" = "off" ] && score=$((score - 15))
[ "${pending_updates:-0}" -gt 0 ] && score=$((score - 8))
[ "$uptime_days" -gt 14 ] && score=$((score - 4))
[ $score -lt 0 ] && score=0

if $JSON; then
    printf '{"host":"%s","os":"%s","filevault":"%s","firewall":"%s","gatekeeper":"%s","sip":"%s","pending_updates":%s,"uptime_days":%s,"health_score":%s}\n' \
        "$(scutil --get ComputerName 2>/dev/null || hostname)" "$os_version" "$filevault" "$firewall" "$gatekeeper" "$sip" "${pending_updates:-0}" "$uptime_days" "$score"
else
    echo "macOS $os_version | FileVault:$filevault Firewall:$firewall Gatekeeper:$gatekeeper SIP:$sip | updates:${pending_updates:-0} uptime:${uptime_days}d | score:$score"
fi
exit 0
