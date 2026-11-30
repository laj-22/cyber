#!/bin/sh
# lab-revert.sh: undo lab-apply.sh.
#
# Why: every network change needs a one-command way back. This restores the network, dhcp and
# firewall configs saved by lab-apply.sh in /etc/lab-backup/, restarts the services, and bounces
# lan4 so the device on it gets a home-network address again.
#
# Usage (from your laptop):  ssh root@<router-ip> 'sh -s' < lab-revert.sh
set -e
[ -f /etc/lab-backup/network ] || { echo "no /etc/lab-backup, nothing to revert"; exit 1; }
cp /etc/lab-backup/network /etc/lab-backup/dhcp /etc/lab-backup/firewall /etc/config/
/etc/init.d/network restart; /etc/init.d/firewall restart; /etc/init.d/dnsmasq restart
ip link set lan4 down; sleep 3; ip link set lan4 up
echo "reverted: lan4 is back in br-lan"
