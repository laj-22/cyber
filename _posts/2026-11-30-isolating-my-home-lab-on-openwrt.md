---
title: "Isolating my home lab on an OpenWrt router"
categories: [Builds]
tags: [homelab, openwrt, firewall, networking, raspberry-pi]
description: One router port turned into an isolated lab network, so a deliberately vulnerable Raspberry Pi can reach the internet but never my home devices.
date: 2026-11-30 18:08:48 +0400
media_subpath: /assets/img/posts/isolating-my-home-lab-on-openwrt
image: https://laj-22.github.io/cyber/assets/img/posts/isolating-my-home-lab-on-openwrt/cover.png
weight: 2
project: Home lab
impact:
  - Lab box reaches the internet but can't open a single connection to home devices (tested)
  - Port-level isolation on the router itself, no extra switch or hardware
  - Change made with a full backup and a 5-minute auto-revert, undone in one command
---
> For educational purposes only. Everything here was done on equipment I own or with explicit permission. Only test networks and systems you own or are authorized to test.
{: .prompt-info }

## Goal

I wanted a Raspberry Pi running Kali for practice labs, including deliberately vulnerable apps. The rule: it may reach the internet, and I may reach it from my laptop, but **it must never be able to start a connection to anything else at home** (servers, laptops, phones).

## Setup

- Router: GL.iNet Flint 2, which runs OpenWrt 21.02 underneath (fw3 / iptables firewall)
- Lab box: Raspberry Pi 5 with Kali on an SD card, plugged into router port `lan4`
- Home network: everything else, on the default `br-lan` bridge

```
Internet ── WAN ── router ──┬── br-lan  (home: Wi-Fi + lan1/2/3/5)
                            └── br-lab  10.10.10.1/24 (lan4 only) ── lab Pi 10.10.10.10
```

## How I built it

**Layer 2.** The switch chip is driven by DSA, so every port is its own Linux interface. I took `lan4` out of `br-lan` and gave it its own bridge, `br-lab`. That is a separate broadcast domain: no ARP or DHCP from the lab reaches home.

```bash
ssh root@<router-ip> "brctl show"
```

![brctl show output: br-lab contains only lan4; br-lan keeps the other LAN ports and Wi-Fi](lab-bridges.png)
_`lan4` now sits alone in its own bridge, `br-lab`. The home bridge `br-lan` keeps the other ports and the Wi-Fi radios._

**Layer 3.** A new interface `lab` at `10.10.10.1/24`, a DHCP pool, and a static lease so the Pi always gets `10.10.10.10` no matter which OS it boots.

![uci show dhcp.labpi output: a static host entry mapping the lab box's MAC to 10.10.10.10](lab-dhcp-lease.png)
_A static DHCP lease pins the lab box's MAC to `10.10.10.10`, so the address survives every re-flash._

**Firewall.** A new zone `lab`:

| Traffic | Policy |
|---|---|
| home → lab | allowed (I can SSH in) |
| lab → home | rejected |
| lab → internet | allowed, NAT |
| lab → router admin | rejected, except DHCP, DNS and ping |

The trick is that the firewall is stateful: my SSH session starts on the allowed side, so the Pi's replies come back, but the Pi can't open anything new towards home.

```bash
ssh root@<router-ip> "uci show firewall.lab; uci show firewall.lab_wan; uci show firewall.lan_lab"
```

![uci show output for the lab firewall zone and its two forwardings](lab-firewall-zone.png)
_The `lab` zone rejects input and forwarding by default. Only two forwardings exist: lab → wan and lan → lab. There is deliberately no lab → lan._

**Safety net.** Before changing anything I took a full config backup, and the change script armed a 5-minute timer that restores the old config unless I confirm. Same idea as `commit confirmed` on Junos.

The script: [lab-apply.sh](/cyber/assets/scripts/lab-apply.sh) (and [lab-revert.sh](/cyber/assets/scripts/lab-revert.sh) to undo it).

## Testing it

From the Pi, try one home device and one internet address:

```bash
ssh kali@10.10.10.10 'ping -c2 -W2 <home-server>; echo ---; ping -c2 1.1.1.1'
```

![ping output: the home server is unreachable via 10.10.10.1, 1.1.1.1 replies](lab-isolation-test.png)
_Isolation working: the router answers "Destination Port Unreachable" for my home server (its REJECT rule), while 1.1.1.1 replies in about 5 ms._

And the direction that should still work, my laptop into the lab:

```bash
ssh kali@10.10.10.10 'hostname; ip -br addr show eth0'
```

![hostname and ip output from the Kali Pi at 10.10.10.10](lab-ssh-from-laptop.png)
_SSH from the home network into the lab still works: the stateful firewall lets the replies back._

## What I'd do differently

- Check the lab box's own firewall *before* moving it. If it only allows SSH from its current subnet, you lock yourself out the moment it moves.
- Any VPN or overlay agent on the lab box tunnels straight around the router firewall. Keep those off lab machines.
