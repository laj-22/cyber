#!/bin/sh
# lab-apply.sh: turn one OpenWrt router port into an isolated lab network.
#
# Why: a practice lab (Kali + deliberately vulnerable apps) must reach the internet and be reachable
# from my laptop, but must never be able to open connections to the rest of my home network.
# Tested on: GL.iNet Flint 2, firmware 4.11.1 (OpenWrt 21.02, fw3/iptables). Other OpenWrt routers:
# check the port name (lan4) and the bridge name (br-lan) first.
#
# What it changes (network, dhcp, firewall configs):
#   - lan4 leaves the home bridge br-lan and gets its own bridge br-lab: 10.10.10.1/24
#   - DHCP pool .100-.199 on br-lab, plus a fixed lease: the lab box's MAC -> 10.10.10.10
#   - firewall zone "lab": lab -> internet allowed, home -> lab allowed,
#     lab -> home blocked, lab -> router admin blocked (only DHCP, DNS, ping)
#
# Safety: copies the three original config files to /etc/lab-backup/ first, and arms a 5-minute
# timer that restores them unless you confirm. Undo any time later with lab-revert.sh.
#
# Usage (from your laptop):
#   ssh root@<router-ip> 'sh -s -- <lab-box-MAC>' < lab-apply.sh
#   ...test, then confirm within 5 min:  ssh root@<router-ip> 'touch /tmp/lab-confirm'
set -e
PI_MAC="${1:?usage: sh -s -- <lab-box-MAC>  (the MAC of the device on lan4)}"

if uci -q get network.lab >/dev/null; then echo "lab already exists, aborting"; exit 1; fi

mkdir -p /etc/lab-backup
cp /etc/config/network /etc/config/dhcp /etc/config/firewall /etc/lab-backup/
echo "saved originals to /etc/lab-backup/"

# Dead-man timer (like Junos 'commit confirmed 5')
cat > /tmp/lab-revert.sh <<'EOF'
sleep 300
[ -f /tmp/lab-confirm ] && { logger -t lab "confirmed, timer exits"; exit 0; }
cp /etc/lab-backup/network /etc/lab-backup/dhcp /etc/lab-backup/firewall /etc/config/
/etc/init.d/network restart; /etc/init.d/firewall restart; /etc/init.d/dnsmasq restart
logger -t lab "NOT confirmed, reverted to /etc/lab-backup"
EOF
rm -f /tmp/lab-confirm
nohup sh /tmp/lab-revert.sh </dev/null >/dev/null 2>&1 &
echo "revert timer armed (5 min), pid $!"

# L2: take lan4 out of br-lan, give it its own bridge
idx=$(uci show network | sed -n "s/^network\.@device\[\([0-9]*\)\]\.name='br-lan'$/\1/p")
[ -n "$idx" ] || { echo "br-lan device not found"; exit 1; }
uci del_list network.@device[$idx].ports='lan4'
uci set network.br_lab=device
uci set network.br_lab.name='br-lab'
uci set network.br_lab.type='bridge'
uci add_list network.br_lab.ports='lan4'

# L3: lab interface (IPv4 only, no ip6assign on purpose)
uci set network.lab=interface
uci set network.lab.device='br-lab'
uci set network.lab.proto='static'
uci set network.lab.ipaddr='10.10.10.1'
uci set network.lab.netmask='255.255.255.0'

# DHCP on lab + static lease for the lab Pi
uci set dhcp.lab=dhcp
uci set dhcp.lab.interface='lab'
uci set dhcp.lab.start='100'
uci set dhcp.lab.limit='100'
uci set dhcp.lab.leasetime='12h'
uci set dhcp.labpi=host
uci set dhcp.labpi.name='labpi'
uci set dhcp.labpi.mac="$PI_MAC"
uci set dhcp.labpi.ip='10.10.10.10'

# Firewall zone + policies
uci set firewall.lab=zone
uci set firewall.lab.name='lab'
uci add_list firewall.lab.network='lab'
uci set firewall.lab.input='REJECT'
uci set firewall.lab.output='ACCEPT'
uci set firewall.lab.forward='REJECT'

uci set firewall.lab_wan=forwarding
uci set firewall.lab_wan.src='lab'
uci set firewall.lab_wan.dest='wan'

uci set firewall.lan_lab=forwarding
uci set firewall.lan_lab.src='lan'
uci set firewall.lan_lab.dest='lab'

uci set firewall.lab_dhcp=rule
uci set firewall.lab_dhcp.name='Lab-DHCP'
uci set firewall.lab_dhcp.src='lab'
uci set firewall.lab_dhcp.proto='udp'
uci set firewall.lab_dhcp.dest_port='67-68'
uci set firewall.lab_dhcp.family='ipv4'
uci set firewall.lab_dhcp.target='ACCEPT'

uci set firewall.lab_dns=rule
uci set firewall.lab_dns.name='Lab-DNS'
uci set firewall.lab_dns.src='lab'
uci set firewall.lab_dns.proto='tcp udp'
uci set firewall.lab_dns.dest_port='53'
uci set firewall.lab_dns.target='ACCEPT'

uci set firewall.lab_ping=rule
uci set firewall.lab_ping.name='Lab-Ping-Gateway'
uci set firewall.lab_ping.src='lab'
uci set firewall.lab_ping.proto='icmp'
uci set firewall.lab_ping.icmp_type='echo-request'
uci set firewall.lab_ping.family='ipv4'
uci set firewall.lab_ping.target='ACCEPT'

uci commit network; uci commit dhcp; uci commit firewall
/etc/init.d/network reload
/etc/init.d/firewall restart
/etc/init.d/dnsmasq restart

# Bounce lan4 so the Pi sees carrier loss and re-DHCPs into 10.10.10.0/24
sleep 5
ip link set lan4 down; sleep 3; ip link set lan4 up

echo "=== verify"
ip -br addr show br-lab
brctl show
uci show dhcp.@dnsmasq[0] | grep -E "interface|notinterface|localservice"
echo "If laptop + SSH still work, confirm within 5 min: ssh root@<router-ip> 'touch /tmp/lab-confirm'"
