#!/bin/bash
# ЛР3 (DHCP). Варіант 0: неправильно вказаний маршрутизатор мережі.
# option routers 192.168.99.1 — адреса поза підмережею 10.0.0.0/8.
line() { echo; echo "=============== $* ==============="; echo; }

sudo pkill -x dhcpd 2>/dev/null; sleep 1
sudo ip netns exec pc2 timeout 10 dhclient -r veth-cli 2>/dev/null
sudo ip netns exec pc2 pkill -f dhclient 2>/dev/null; sleep 1
sudo ip netns exec pc2 ip addr flush dev veth-cli 2>/dev/null
sudo ip netns exec pc2 ip route flush dev veth-cli 2>/dev/null
# скинути збережену оренду клієнта, інакше він піде одразу в REQUEST
# і цикл DORA не буде видно повністю
sudo rm -f /var/lib/dhcp/dhclient*.leases

line "КРОК 1. Внесення дефекту в /etc/dhcp/dhcpd.conf"
sudo tee /etc/dhcp/dhcpd.conf >/dev/null <<'CONF'
default-lease-time 600;
max-lease-time 7200;
option subnet-mask 255.0.0.0;
option broadcast-address 10.255.255.255;
option routers 192.168.99.1;
option domain-name-servers 192.168.252.1, 8.8.8.8;
option domain-name "mydomain.example";

subnet 10.0.0.0 netmask 255.0.0.0 {
range 10.0.0.10 10.0.0.20;
}
CONF
echo "було:  option routers 10.0.0.1;      (шлюз у підмережі 10.0.0.0/8)"
echo "стало: option routers 192.168.99.1;  (адреса поза підмережею)"
echo
grep -n "option routers" /etc/dhcp/dhcpd.conf

line "КРОК 2. Перевірка синтаксису — дефект НЕ виявляється"
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf > /tmp/synt.txt 2>&1
RC=$?
grep -E "Config file|error|Error" /tmp/synt.txt | head -3
echo "код повернення dhcpd -t: $RC  (0 = конфігурація синтаксично коректна)"

line "КРОК 3. Старт захоплення і сервера"
sudo rm -f /tmp/dhcp_bad.pcap /var/lib/dhcp/dhcpd.leases
sudo touch /var/lib/dhcp/dhcpd.leases && sudo chmod 777 /var/lib/dhcp/dhcpd.leases
sudo nohup tshark -i veth-srv -f "port 67 or port 68" -w /tmp/dhcp_bad.pcap -a duration:25 >/dev/null 2>&1 &
sleep 3
sudo dhcpd -cf /etc/dhcp/dhcpd.conf veth-srv 2>&1 | grep -E "Listening|Sending on *LPF"
pgrep -x dhcpd >/dev/null && echo "dhcpd ЗАПУСТИВСЯ попри дефект (PID $(pgrep -x dhcpd))"

line "КРОК 4. Клієнт запитує адресу"
sudo ip netns exec pc2 timeout 20 dhclient -v veth-cli 2>&1 | grep -E "DHCP|bound|RTNETLINK|unreachable|SIOC" | head -10

line "КРОК 5. Результат на клієнті"
echo "--- адреса ---"
sudo ip netns exec pc2 ip -br addr show veth-cli
echo "--- маршрути ---"
sudo ip netns exec pc2 ip route
echo
if sudo ip netns exec pc2 ip route | grep -q '^default'; then
    echo "маршрут за замовчуванням: Є"
else
    echo "маршрут за замовчуванням: ВІДСУТНІЙ"
fi

line "КРОК 6. Наслідок: зв'язок за межі підмережі"
sudo ip netns exec pc2 timeout 6 ping -c 2 -W 2 8.8.8.8 > /tmp/ping.txt 2>&1
RC=$?
tail -4 /tmp/ping.txt
echo "код повернення ping: $RC"

line "КРОК 7. Що саме сервер надіслав у DHCP ACK"
sleep 12
sudo cp /tmp/dhcp_bad.pcap /home/ubuntu/dhcp_bad.pcap
sudo chown ubuntu:ubuntu /home/ubuntu/dhcp_bad.pcap
tshark -r /home/ubuntu/dhcp_bad.pcap 2>/dev/null
echo
echo "--- опція Router у DHCP ACK ---"
tshark -r /home/ubuntu/dhcp_bad.pcap -Y 'dhcp.option.dhcp == 5' -T fields -e dhcp.option.router 2>/dev/null | sort -u
echo
echo "--- для порівняння, робоча конфігурація ---"
tshark -r /home/ubuntu/dhcp_ok.pcap -Y 'dhcp.option.dhcp == 5' -T fields -e dhcp.option.router 2>/dev/null | sort -u
