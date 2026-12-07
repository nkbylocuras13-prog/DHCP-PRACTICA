#!/bin/bash
# Provisionado del servidor: DHCP + routing + NAT
set -eux
export DEBIAN_FRONTEND=noninteractive

# --- 1. Instalación y configuración del servicio DHCP ---
apt-get update
apt-get install -y isc-dhcp-server iptables

[ -f /etc/dhcp/dhcpd.conf.bak ] || cp /etc/dhcp/dhcpd.conf /etc/dhcp/dhcpd.conf.bak
install -m 644 /tmp/dhcpd.conf /etc/dhcp/dhcpd.conf
install -m 644 /tmp/isc-dhcp-server /etc/default/isc-dhcp-server

dhcpd -t -cf /etc/dhcp/dhcpd.conf
systemctl restart isc-dhcp-server

# --- 2. IP forwarding (ahora y de forma persistente) ---
echo "1" > /proc/sys/net/ipv4/ip_forward
echo "net.ipv4.ip_forward=1" > /etc/sysctl.d/99-ip-forward.conf

# --- 3. NAT: la red interna sale por eth1 (red pública) ---
iptables -t nat -C POSTROUTING -s 192.168.57.0/24 -o eth1 -j MASQUERADE 2>/dev/null \
  || iptables -t nat -A POSTROUTING -s 192.168.57.0/24 -o eth1 -j MASQUERADE

# --- 4. Ruta por defecto por la red pública ---
# Gateway que el router de la red pública entregó a eth1 (si no se encuentra, 192.168.68.1)
GW=$(awk '/option routers/ {gsub(";", "", $3); gw=$3} END {print gw}' /var/lib/dhcp/dhclient.eth1.leases 2>/dev/null || true)
GW=${GW:-192.168.68.1}
ip r del default via 10.0.2.2 || true
ip r replace default via "$GW" dev eth1
ip r
