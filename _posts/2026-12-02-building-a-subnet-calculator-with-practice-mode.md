---
title: "A Free Online and Offline Subnetting Toolkit for Penetration Testers and Defenders"
categories: [Builds]
tags: [tools, subnetting, networking, segmentation, pentesting, ipv6]
description: A free online and offline subnetting toolkit for security work, covering scoping, segmentation design, IPv4 and IPv6, and endless practice that pinpoints the exact mistake behind a wrong answer.
weight: 2
project:
impact:
  - One page covers every subnetting task, from a single mask to nested VLAN plans with Cisco config
  - Endless practice in 26 question types; a wrong answer is matched to the classic mistake behind it
  - 122 automated tests, including every answer recomputed independently and a real-browser run
image: https://laj-22.github.io/cyber/assets/img/posts/building-a-subnet-calculator-with-practice-mode/cover.png
date: 2026-12-02 19:27:40 +0400
media_subpath: /assets/img/posts/building-a-subnet-calculator-with-practice-mode
---
> For educational purposes only. Everything here was done on equipment I own or with explicit permission. Only test networks and systems you own or are authorized to test.
{: .prompt-info }

## Why subnetting matters in security

Every network engagement and every defensive design starts with knowing exactly which addresses you are dealing with. A wrong mask is not a small error in security work: it means scanning a host that is out of scope, or leaving a segment unprotected.

**In penetration testing**, subnetting decides:

- **Scope.** Rules of engagement are written as ranges and CIDR blocks. Turning "10.0.0.5 - 10.0.0.40" into exact blocks, and knowing that a /16 is 65,534 hosts before you sweep it, keeps a test legal and on schedule.
- **Mapping after a foothold.** A compromised host's IP and mask tell you which internal network it sits on. Every new interface or route is another segment to enumerate.
- **Pivoting.** Reaching a new subnet means knowing its range, its gateway and which addresses are actually usable.
- **Findings.** A flat network, where users, servers and management share one large subnet with no filtering, is a finding in its own right, because it lets an attacker move laterally.

**In defence**, the same maths builds the walls:

- **Segmentation.** VLANs and subnets separate users, servers, management, guests and payment systems, so one compromised laptop cannot reach everything.
- **Firewall rules and ACLs** are written in CIDR blocks, summary routes and wildcard masks. A rule with an off-by-one mask either blocks production or leaves a gap.
- **Containment and monitoring.** Isolating an infected segment, reading alerts and building allowlists all depend on knowing exactly where a subnet starts and ends.

Most subnet calculators answer one question: network, broadcast, host range. I wanted one tool for the whole job, from a single mask to a full segmented address plan. I also wanted a way to **practise** that explains *why* an answer is wrong, not just that it is.

So I built one free page that does all of it:

- **Online:** open **[laj-22.github.io/subnet-calculator](https://laj-22.github.io/subnet-calculator/)** in any browser.
- **Offline:** download `index.html` from the [GitHub repo](https://github.com/laj-22/subnet-calculator) and open it on your laptop. It is a single file and needs no internet, which helps on an isolated lab network or a client site.

## Practice that explains the mistake

The practice mode generates endless random questions in 26 types across five topics (IPv4 basics, masks, subnetting and design, binary and hex, IPv6), at three difficulty levels. It accepts any valid form of an answer: `/26`, `26` and `255.255.255.192` are all correct.

Subnetting mistakes are very predictable, so for each question the generator also works out the classic wrong answers: the broadcast instead of the network, forgetting the −2, counting subnets from 0 instead of 1, using the mask octet as the block size, the wildcard instead of the mask, `::` twice in an IPv6 address, the EUI-64 bit left unflipped. If your answer matches one, it tells you which mistake you made before showing the worked steps.

![A practice question where 65536 was entered for a /16; the tool flags it as forgetting to subtract 2](subnet-practice-mistake.png)
_65,536 is every address in a /16. The tool recognises the missing −2 and says so._

## What it does

The tools are grouped by the job you are doing, so the page never turns into one long scroll:

- **Look up:** full subnet details for any IP and mask, with the by-hand "magic number" steps. Type only a mask (`/27`) to see everything it gives you. Plus an "is this IP inside / same subnet?" check, and decimal, hex, binary and IPv6 conversions, including EUI-64.
- **Size & split:** the smallest subnet for N devices (with growth and a gateway), equal splits by subnets, hosts or both, and VLSM.
- **Design:** a VLAN planner for nested segmentation, summary routes, and range to CIDR.
- **Learn & practise:** endless practice questions, a quick guide, and a cheat table of every prefix.

![The calculator showing every detail of 192.168.1.130/26, a binary bit view and the by-hand steps](subnet-calculator.png)
_Every result comes with the working: block size, interesting octet and why 64 addresses give 62 usable hosts._

It handles the edge cases that catch people out: /31 point-to-point links (RFC 3021), /32 host routes, the old 2ⁿ − 2 subnet rule, private, CGNAT and APIPA ranges, and IPv6 shortest form (RFC 5952).

## Segmentation inside segmentation

The part I use most for design is the VLAN planner. You describe the network as an indented tree (company, site, building, VLANs) with the number of devices in each VLAN:

```
10.0.0.0/16 Campus
  HQ
    Users     vlan=10 hosts=400
    Voice     vlan=20 hosts=200
  Branch-1 /20
    Users     vlan=110 hosts=100
```

It sizes everything from the bottom up, then places the largest blocks first and aligns each block to its own size. The result: **every site and building is one contiguous block, so it summarises to a single route.** Each VLAN gets its subnet, gateway, client range and broadcast, and it can print the Cisco VLAN, SVI and DHCP configuration for each site.

![The VLAN planner output: each group as one summary route, each VLAN with its gateway and client range, and generated Cisco config](subnet-vlan-plan.png)
_HQ becomes one /21 and Branch-1 one /20, so each site is a single route and a single firewall object._

## How I tested it

A calculator that is wrong is worse than none, so most of the work went into testing:

- **Independent answers.** Every formula in the page is checked against Python's built-in `ipaddress` module on thousands of random inputs. Every practice answer is recomputed separately in Python, and every "your mistake" explanation is checked to fire on exactly the wrong answer it describes.
- **The real page.** A test opens the page in headless Chrome, clicks every tab and example, and answers 450 practice questions through the actual buttons, at desktop and phone width. It also fails if the page ever scrolls sideways on a phone.

The tests found three real bugs before anyone else could:

- A /48 split into /52s has only 16 subnets, but the generator could ask for subnet 27.
- One "wrong answer" generator could build an octet of 383.
- The page hid any mistake explanation that contained the word "first", because it used that word to detect format errors.

## Terminal version

The same maths is available as `subnet.py` (Python 3, no installs), which is useful on a box without a browser. It also reads the machine's interfaces and **all** of its routing tables, so `subnet routes` shows which networks are reachable through a VPN. WireGuard-based VPNs keep their routes in a separate table (52) that plain `ip route` does not show.

```bash
python3 subnet.py 192.168.1.130/26
python3 subnet.py split 192.168.1.0/24 --count 5 --hosts 25
python3 subnet.py routes
```

---

_AI tools assisted me with parts of the code._
