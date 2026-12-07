#!/bin/bash
# ЛР3 (DHCP). Робоча конфігурація: повний цикл DORA.
line() { echo; echo "=============== $* ==============="; echo; }

sudo pkill -x dhcpd 2>/dev/null; sleep 1
sudo ip netns exec pc2 pkill -f dhclient 2>/dev/null; sleep 1

line "КРОК 1. Інтерфейс сервера у /etc/default/isc-dhcp-server"
sudo sed -i 's/^INTERFACESv4=.*/INTERFACESv4="veth-srv"/' /etc/default/isc-dhcp-server
grep -E '^INTERFACESv4' /etc/default/isc-dhcp-server

line "КРОК 2. Конфігурація /etc/dhcp/dhcpd.conf"
sudo tee /etc/dhcp/dhcpd.conf >/dev/null <<'CONF'
default-lease-time 600;
max-lease-time 7200;
option subnet-mask 255.0.0.0;
option broadcast-address 10.255.255.255;
option routers 10.0.0.1;
option domain-name-servers 192.168.252.1, 8.8.8.8;
option domain-name "mydomain.example";

subnet 10.0.0.0 netmask 255.0.0.0 {
range 10.0.0.10 10.0.0.20;
}
CONF
cat /etc/dhcp/dhcpd.conf

line "КРОК 3. Перевірка синтаксису конфігурації"
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf 2>&1 | tail -4

line "КРОК 4. Підготовка файлу оренд"
sudo rm -f /var/lib/dhcp/dhcpd.leases
sudo touch /var/lib/dhcp/dhcpd.leases
sudo chmod 777 /var/lib/dhcp/dhcpd.leases
ls -la /var/lib/dhcp/dhcpd.leases

line "КРОК 5. Старт захоплення трафіку на veth-srv"
sudo rm -f /tmp/dhcp_ok.pcap
sudo nohup tshark -i veth-srv -f "port 67 or port 68" -w /tmp/dhcp_ok.pcap -a duration:25 >/dev/null 2>&1 &
sleep 3
echo "tshark запущено"

line "КРОК 6. Запуск DHCP-сервера"
sudo dhcpd -cf /etc/dhcp/dhcpd.conf veth-srv 2>&1 | tail -8
sleep 2
pgrep -x dhcpd >/dev/null && echo "dhcpd працює, PID $(pgrep -x dhcpd)" || echo "dhcpd НЕ запустився"

line "КРОК 7. Стан клієнта ДО отримання адреси"
sudo ip netns exec pc2 ip -br addr show veth-cli
sudo ip netns exec pc2 ip route || echo "(таблиця маршрутів порожня)"

line "КРОК 8. Запит адреси клієнтом"
sudo ip netns exec pc2 timeout 20 dhclient -v -lf /tmp/pc2.leases veth-cli 2>&1 | tail -14

line "КРОК 9. Стан клієнта ПІСЛЯ отримання адреси"
sudo ip netns exec pc2 ip -br addr show veth-cli
echo "--- маршрути ---"
sudo ip netns exec pc2 ip route

line "КРОК 10. Файл оренд на сервері"
sleep 2
sudo cat /var/lib/dhcp/dhcpd.leases | grep -v '^#' | tail -20

line "КРОК 11. Захоплений обмін"
sleep 12
sudo cp /tmp/dhcp_ok.pcap /home/ubuntu/dhcp_ok.pcap
sudo chown ubuntu:ubuntu /home/ubuntu/dhcp_ok.pcap
tshark -r /home/ubuntu/dhcp_ok.pcap 2>/dev/null
