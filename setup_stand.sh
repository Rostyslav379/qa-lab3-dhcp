#!/bin/bash
# ЛР3 (DHCP). Ізольований стенд усередині qa-lab.
#
# Топологія:
#   root namespace          netns pc2
#   ┌──────────────┐        ┌──────────────┐
#   │ PC1 (сервер) │        │ PC2 (клієнт) │
#   │   veth-srv   ├────────┤   veth-cli   │
#   │  10.0.0.1/8  │        │  (без адреси)│
#   └──────────────┘        └──────────────┘
#
# Пара veth утворює окремий broadcast-домен, тому DHCP-трафік не виходить
# за межі віртуальної машини і не впливає на інші вузли мережі multipass.

set -e

sudo ip netns del pc2 2>/dev/null || true
sudo ip link del veth-srv 2>/dev/null || true

sudo ip netns add pc2
sudo ip link add veth-srv type veth peer name veth-cli
sudo ip link set veth-cli netns pc2

sudo ip addr add 10.0.0.1/8 dev veth-srv
sudo ip link set veth-srv up

sudo ip netns exec pc2 ip link set lo up
sudo ip netns exec pc2 ip link set veth-cli up

echo "=== PC1 (сервер), root namespace ==="
ip -br addr show veth-srv
echo
echo "=== PC2 (клієнт), namespace pc2 ==="
sudo ip netns exec pc2 ip -br addr show veth-cli
echo
echo "MAC PC2: $(sudo ip netns exec pc2 cat /sys/class/net/veth-cli/address)"
echo
echo "Стенд готовий."
