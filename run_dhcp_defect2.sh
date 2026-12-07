#!/bin/bash
# ЛР3 (DHCP). Власний дефект: діапазон адрес поза оголошеною підмережею.
line() { echo; echo "=============== $* ==============="; echo; }

sudo pkill -x dhcpd 2>/dev/null; sleep 1

line "КРОК 1. Внесення дефекту: range поза межами subnet"
sudo tee /etc/dhcp/dhcpd.conf >/dev/null <<'CONF'
default-lease-time 600;
max-lease-time 7200;
option subnet-mask 255.0.0.0;
option broadcast-address 10.255.255.255;
option routers 10.0.0.1;
option domain-name-servers 192.168.252.1, 8.8.8.8;
option domain-name "mydomain.example";

subnet 10.0.0.0 netmask 255.0.0.0 {
range 192.168.5.10 192.168.5.20;
}
CONF
sed -n '10,12p' /etc/dhcp/dhcpd.conf
echo
echo "підмережа оголошена як 10.0.0.0/8, а діапазон видачі — з 192.168.5.0/24"

line "КРОК 2. Перевірка синтаксису"
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf > /tmp/s2.txt 2>&1
RC=$?
grep -vE "^$|Internet Systems|Copyright|All rights|For info|^Config file|^Database file|^PID file" /tmp/s2.txt | head -5
echo "код повернення dhcpd -t: $RC"

line "КРОК 3. Спроба запустити сервер"
sudo dhcpd -cf /etc/dhcp/dhcpd.conf veth-srv > /tmp/d2.txt 2>&1
RC=$?
grep -vE "^$|Internet Systems|Copyright|All rights|For info|^Config file|^Database file|^PID file|^ldap|^Wrote" /tmp/d2.txt | head -6
echo "код повернення dhcpd: $RC"
sleep 1
if pgrep -x dhcpd >/dev/null; then echo "dhcpd працює"; else echo "dhcpd НЕ ЗАПУСТИВСЯ"; fi

line "КРОК 4. Відновлення робочої конфігурації"
sudo sed -i 's/^range .*/range 10.0.0.10 10.0.0.20;/' /etc/dhcp/dhcpd.conf
sudo dhcpd -t -cf /etc/dhcp/dhcpd.conf >/dev/null 2>&1 && echo "конфігурацію відновлено, синтаксис коректний"
