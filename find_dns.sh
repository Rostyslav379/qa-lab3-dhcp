#!/bin/bash
# Визначення адреси DNS-сервера за захопленим трафіком (крок методички).
echo "=== /etc/resolv.conf ==="
cat /etc/resolv.conf | grep -v '^#' | grep -v '^$'
echo
echo "=== resolvectl: реальний upstream ==="
resolvectl status | grep -E "Current DNS Server|DNS Servers" | head -3
echo
echo "=== захоплення DNS-запиту на enp0s1 ==="
sudo rm -f /tmp/dns.pcap
sudo nohup tshark -i enp0s1 -f "port 53" -w /tmp/dns.pcap -a duration:10 >/dev/null 2>&1 &
sleep 3
getent hosts wikipedia.org >/dev/null 2>&1
getent hosts github.com  >/dev/null 2>&1
sleep 8
sudo cp /tmp/dns.pcap /home/ubuntu/dns.pcap && sudo chown ubuntu:ubuntu /home/ubuntu/dns.pcap
echo
tshark -r /home/ubuntu/dns.pcap 2>/dev/null | head -6
echo
echo "=== адреса DNS-сервера з захоплення ==="
tshark -r /home/ubuntu/dns.pcap -Y 'dns.flags.response == 0' -T fields -e ip.dst 2>/dev/null | sort -u
