# DHCP. Práctica A

Servidor DHCP (`server`) conectado a una red pública (bridge) y a la red interna `intnet` (`192.168.57.0/24`), con dos clientes: `c1` (IP dinámica) y `printer` (IP fija por MAC: `192.168.57.111`).

> Convención de este documento: cada paso incluye **el comando** y **su salida real en texto**. Todos los comandos se ejecutan en **Git Bash** (host Windows), salvo los marcados dentro de cada VM.

## Índice

0. [Preparación del repositorio](#0-preparación-del-repositorio)
1. [Servidor Linux](#1-servidor-linux)
2. [Configuración del servicio DHCP](#2-configuración-del-servicio-dhcp)
3. [Cliente c1](#3-cliente-c1)
4. [IP fija por MAC: printer](#4-ip-fija-por-mac-printer)
5. [Routing y NAT](#5-routing-y-nat)
6. [Automatización con Vagrant](#6-automatización-con-vagrant)

---

## 0. Preparación del repositorio

### 0.1 Crear el repositorio y estructura

```bash
$ mkdir dhcp-practica && cd dhcp-practica
$ git init
$ mkdir doc provision
$ touch doc/README.md
$ git add .
$ git commit -m "Primer commit"
```

### 0.2 Conexión con GitHub

```bash
$ git remote add origin https://github.com/nkbylocuras13-prog/DHCP-PRACTICA.git
$ git branch -M main
$ git push -u origin main
```

---

## 1. Servidor Linux

### 1.1 Vagrantfile inicial

```ruby
Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"

  config.vm.define "server" do |srv|
    srv.vm.hostname = "server"
    # eth1: red pública (bridge)
    srv.vm.network "public_network", bridge: "Realtek PCIe 2.5GbE Family Controller"
    # eth2: red interna intnet
    srv.vm.network "private_network",
                   ip: "192.168.57.10",
                   virtualbox__intnet: "intnet"
  end
end
```

### 1.2 Comprobación de interfaces

```text
$ vagrant up server
$ vagrant ssh server
vagrant@server:~$ ip a
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
    link/ether 08:00:27:8d:c0:4d brd ff:ff:ff:ff:ff:ff
    altname enp0s3
    inet 10.0.2.15/24 brd 10.0.2.255 scope global dynamic eth0
       valid_lft 86379sec preferred_lft 86379sec
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
    link/ether 08:00:27:44:85:b6 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.68.56/22 brd 192.168.71.255 scope global dynamic eth1
       valid_lft 7182sec preferred_lft 7182sec
4: eth2: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
    link/ether 08:00:27:f0:c4:ab brd ff:ff:ff:ff:ff:ff
    altname enp0s9
    inet 192.168.57.10/24 brd 192.168.57.255 scope global eth2
       valid_lft forever preferred_lft forever

vagrant@server:~$ ip r
default via 10.0.2.2 dev eth0
10.0.2.0/24 dev eth0 proto kernel scope link src 10.0.2.15
192.168.57.0/24 dev eth2 proto kernel scope link src 192.168.57.10
192.168.68.0/22 dev eth1 proto kernel scope link src 192.168.68.56
```

- `eth0`: NAT de Vagrant (`10.0.2.15`).
- `eth1`: red pública bridge (`192.168.68.56/22`).
- `eth2`: red interna `intnet` (`192.168.57.10/24`).

### 1.3 Instalación del servicio e interfaz de escucha

```text
vagrant@server:~$ sudo apt-get update && sudo apt-get install -y isc-dhcp-server
vagrant@server:~$ sudo cp /etc/dhcp/dhcpd.conf /etc/dhcp/dhcpd.conf.bak
vagrant@server:~$ sudo sed -i 's/^INTERFACESv4=.*/INTERFACESv4="eth2"/' /etc/default/isc-dhcp-server
vagrant@server:~$ grep INTERFACES /etc/default/isc-dhcp-server
INTERFACESv4="eth2"
INTERFACESv6=""
```

El servicio falla inicialmente al reiniciar porque aún no hay ninguna subred declarada en `dhcpd.conf`:

```text
vagrant@server:~$ sudo journalctl -u isc-dhcp-server --no-pager | tail -n 5
Dec 07 11:58:08 server dhcpd[2135]: Not configured to listen on any interfaces!
```

Se escucha únicamente por `eth2` para no ofrecer direcciones en la red pública. Se exporta la configuración y se consulta el gateway de la red puente:

```text
$ vagrant ssh server -c "cat /etc/default/isc-dhcp-server" > provision/isc-dhcp-server
$ vagrant ssh server -c "grep routers /var/lib/dhcp/dhclient.eth1.leases"
  option routers 192.168.68.1;
```

---

## 2. Configuración del servicio DHCP

### 2.1 Fichero `/etc/dhcp/dhcpd.conf`

Parámetros globales (lease por defecto de 1 día = `86400` s, máximo de 8 días = `691200` s, dominio y DNS) y subred `192.168.57.0/24` con rango dinámico `.20`–`.50`:

```text
vagrant@server:~$ sudo tee /etc/dhcp/dhcpd.conf > /dev/null << 'EOF2'
default-lease-time 86400;
max-lease-time 691200;
option domain-name "enriq.test";
option domain-name-servers 10.0.0.2, 4.4.4.4;
authoritative;

subnet 192.168.57.0 netmask 255.255.255.0 {
  range 192.168.57.20 192.168.57.50;
  option routers 192.168.57.10;
}
EOF2
```

### 2.2 Verificación y exportación

```text
vagrant@server:~$ sudo dhcpd -t
Internet Systems Consortium DHCP Server 4.4.1
Config file: /etc/dhcp/dhcpd.conf
Database file: /var/lib/dhcp/dhcpd.leases
PID file: /var/run/dhcpd.pid

vagrant@server:~$ sudo systemctl restart isc-dhcp-server
vagrant@server:~$ sudo systemctl status isc-dhcp-server --no-pager
● isc-dhcp-server.service - LSB: DHCP server
     Loaded: loaded (/etc/init.d/isc-dhcp-server; generated)
     Active: active (running) since Mon 2026-12-07 12:10:45 UTC; 12ms ago
     CGroup: /system.slice/isc-dhcp-server.service
             └─2224 /usr/sbin/dhcpd -4 -q -cf /etc/dhcp/dhcpd.conf eth2

vagrant@server:~$ sudo ss -lun
State   Recv-Q  Send-Q   Local Address:Port    Peer Address:Port
UNCONN  0       0              0.0.0.0:67           0.0.0.0:*
UNCONN  0       0            127.0.0.1:323          0.0.0.0:*
UNCONN  0       0              0.0.0.0:68           0.0.0.0:*
UNCONN  0       0              0.0.0.0:68           0.0.0.0:*
UNCONN  0       0                [::1]:323             [::]:*
```

El puerto UDP **67** corresponde al servidor DHCP escuchando en `eth2`. Se guarda el fichero en `provision/dhcpd.conf`:

```text
$ vagrant ssh server -c "cat /etc/dhcp/dhcpd.conf" > provision/dhcpd.conf
$ cat provision/dhcpd.conf
default-lease-time 86400;
max-lease-time 691200;
option domain-name "enriq.test";
option domain-name-servers 10.0.0.2, 4.4.4.4;
authoritative;

subnet 192.168.57.0 netmask 255.255.255.0 {
  range 192.168.57.20 192.168.57.50;
  option routers 192.168.57.10;
}
```

---

## 3. Cliente c1

`c1` es una segunda VM conectada a `intnet` con `eth1` configurada como cliente DHCP.

### 3.1 Configuración de red obtenida

```text
$ vagrant up c1
$ vagrant ssh c1
vagrant@c1:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:2e:d9:14 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.20/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 86306sec preferred_lft 86306sec
    inet6 fe80::a00:27ff:fe2e:d914/64 scope link
       valid_lft forever preferred_lft forever

vagrant@c1:~$ ip r
default via 10.0.2.2 dev eth0
10.0.2.0/24 dev eth0 proto kernel scope link src 10.0.2.15
192.168.57.0/24 dev eth1 proto kernel scope link src 192.168.57.20
```

`c1` obtiene `192.168.57.20/24`, la primera dirección disponible del rango dinámico `.20`–`.50`.

### 3.2 Liberar y renovar la IP

Al liberar con `dhclient -r` indicando el PID activo (`/run/dhclient.eth1.pid`), el cliente envía `DHCPRELEASE` y pierde su IPv4; al renovar con `dhclient`, completa el intercambio `DHCPDISCOVER` → `DHCPOFFER` → `DHCPREQUEST` → `DHCPACK` obteniendo `192.168.57.21`:

```text
vagrant@c1:~$ sudo dhclient -v -r -pf /run/dhclient.eth1.pid eth1
DHCPRELEASE of 192.168.57.21 on eth1 to 192.168.57.10 port 67

vagrant@c1:~$ sudo dhclient -v eth1
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 5
DHCPOFFER of 192.168.57.21 from 192.168.57.10
DHCPREQUEST for 192.168.57.21 on eth1 to 255.255.255.255 port 67
DHCPACK of 192.168.57.21 from 192.168.57.10
bound to 192.168.57.21 -- renewal in 36860 seconds.
```

*(Nota: se libera primero el cliente lanzado por `ifup` usando su PID para evitar tener dos procesos `dhclient` simultáneos asignando dos IPs a la vez sobre `eth1`).*

### 3.3 Mensajes DHCP y base de datos de leases en el servidor

```text
$ vagrant ssh server -c "sudo journalctl -u isc-dhcp-server --no-pager | grep -E 'DHCP(DISCOVER|OFFER|REQUEST|ACK|RELEASE)' | tail -n 9"
Dec 07 12:37:17 server dhcpd[2010]: DHCPDISCOVER from 08:00:27:2e:d9:14 via eth2
Dec 07 12:37:17 server dhcpd[2010]: DHCPOFFER on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:17 server dhcpd[2010]: DHCPREQUEST for 192.168.57.20 (192.168.57.10) from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:17 server dhcpd[2010]: DHCPACK on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:21 server dhcpd[2010]: DHCPRELEASE of 192.168.57.21 from 08:00:27:2e:d9:14 (c1) via eth2 (found)
Dec 07 12:37:21 server dhcpd[2010]: DHCPDISCOVER from 08:00:27:2e:d9:14 via eth2
Dec 07 12:37:22 server dhcpd[2010]: DHCPOFFER on 192.168.57.21 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:22 server dhcpd[2010]: DHCPREQUEST for 192.168.57.21 (192.168.57.10) from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:22 server dhcpd[2010]: DHCPACK on 192.168.57.21 to 08:00:27:2e:d9:14 (c1) via eth2
```

Fragmento de `/var/lib/dhcp/dhcpd.leases` reflejando el cambio de estado (`free` tras `DHCPRELEASE` y `active` de nuevo con duración de 24 horas):

```text
$ vagrant ssh server -c "sudo tail -n 22 /var/lib/dhcp/dhcpd.leases"
lease 192.168.57.21 {
  starts 1 2026/12/07 12:35:53;
  ends 1 2026/12/07 12:37:21;
  tstp 1 2026/12/07 12:37:21;
  cltt 1 2026/12/07 12:35:53;
  binding state free;
  hardware ethernet 08:00:27:2e:d9:14;
}
lease 192.168.57.21 {
  starts 1 2026/12/07 12:37:22;
  ends 2 2026/12/08 12:37:22;
  cltt 1 2026/12/07 12:37:22;
  binding state active;
  next binding state free;
  rewind binding state free;
  hardware ethernet 08:00:27:2e:d9:14;
  client-hostname "c1";
}
```

---

## 4. IP fija por MAC: printer

`printer` recibe siempre `192.168.57.111` (fuera del rango dinámico `.20`–`.50`) mediante su MAC fija (`08:00:27:aa:aa:01`) con un lease de 2 horas (`7200` s).

### 4.1 Configuración en `/etc/dhcp/dhcpd.conf`

```text
host printer {
  hardware ethernet 08:00:27:aa:aa:01;
  fixed-address 192.168.57.111;
  default-lease-time 7200;
}
```

### 4.2 Comprobación en el cliente `printer` y en el servidor

Tras dos ciclos de liberación (`ifdown eth1`) y renovación (`ifup eth1`), `printer` mantiene siempre `192.168.57.111` y un `valid_lft` de `7200sec`:

```text
vagrant@printer:~$ sudo ifdown eth1 && sudo ifup eth1
DHCPRELEASE of 192.168.57.111 on eth1 to 192.168.57.10 port 67
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 6
DHCPOFFER of 192.168.57.111 from 192.168.57.10
DHCPREQUEST for 192.168.57.111 on eth1 to 255.255.255.255 port 67
DHCPACK of 192.168.57.111 from 192.168.57.10
bound to 192.168.57.111 -- renewal in 2939 seconds.

vagrant@printer:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:aa:aa:01 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.111/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 7200sec preferred_lft 7200sec
    inet6 fe80::a00:27ff:feaa:aa01/64 scope link
       valid_lft forever preferred_lft forever
```

Registros en `server` (las asignaciones estáticas con `fixed-address` no se escriben en `dhcpd.leases`, de ahí que `DHCPRELEASE` muestre `(not found)` y `dhcpd.leases` no contenga entradas para `.111`):

```text
$ vagrant ssh server -c "sudo journalctl -u isc-dhcp-server --no-pager | grep -i 'aa:aa:01' | tail -n 5"
Dec 07 12:47:52 server dhcpd[2148]: DHCPRELEASE of 192.168.57.111 from 08:00:27:aa:aa:01 via eth2 (not found)
Dec 07 12:47:58 server dhcpd[2148]: DHCPDISCOVER from 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:58 server dhcpd[2148]: DHCPOFFER on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:58 server dhcpd[2148]: DHCPREQUEST for 192.168.57.111 (192.168.57.10) from 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:58 server dhcpd[2148]: DHCPACK on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2

$ vagrant ssh server -c "sudo grep '192.168.57.111' /var/lib/dhcp/dhcpd.leases"
(sin salida)

$ vagrant ssh server -c "grep -A 4 'host printer' /etc/dhcp/dhcpd.conf"
host printer {
  hardware ethernet 08:00:27:aa:aa:01;
  fixed-address 192.168.57.111;
  default-lease-time 7200;
}
```

---

## 5. Routing y NAT

El servidor enruta el tráfico entre la red interna (`eth2`, `192.168.57.0/24`) y la red pública (`eth1`, bridge) aplicando NAT (`MASQUERADE`).

### 5.1 Servidor (`provision/server.sh`)

```bash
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
```

Decisiones técnicas:
- `ip_forward` queda persistente en `/etc/sysctl.d/99-ip-forward.conf`.
- `iptables -C` evita duplicar la regla `MASQUERADE` si se reejecuta `vagrant provision server`.
- El gateway de `eth1` (`192.168.68.1`) se extrae dinámicamente del lease de `dhclient` para mantener portabilidad entre redes.

Comprobación en `server`:

```text
$ vagrant ssh server -c "cat /proc/sys/net/ipv4/ip_forward; cat /etc/sysctl.d/99-ip-forward.conf"
1
net.ipv4.ip_forward=1

$ vagrant ssh server -c "sudo iptables -t nat -L POSTROUTING -n -v"
Chain POSTROUTING (policy ACCEPT 0 packets, 0 bytes)
 pkts bytes target     prot opt in     out     source               destination
    3   228 MASQUERADE  0    --  *      eth1    192.168.57.0/24      0.0.0.0/0

$ vagrant ssh server -c "ip r"
default via 192.168.68.1 dev eth1
10.0.2.0/24 dev eth0 proto kernel scope link src 10.0.2.15
192.168.57.0/24 dev eth2 proto kernel scope link src 192.168.57.10
192.168.68.0/22 dev eth1 proto kernel scope link src 192.168.68.57
```

### 5.2 Clientes (`provision/client.sh`)

```bash
#!/bin/bash
# Provisionado de los clientes (c1 y printer): el servidor DHCP es su gateway
set -eux
ip r del default via 10.0.2.2 || true
ip r replace default via 192.168.57.10 dev eth1
ip r
```

Opciones DHCP recibidas y configuración de red en `c1` y `printer`:

```text
$ vagrant ssh c1 -c "grep -E 'domain-name|routers' /var/lib/dhcp/dhclient.eth1.leases; cat /etc/resolv.conf"
  option routers 192.168.57.10;
  option domain-name-servers 10.0.0.2,4.4.4.4;
  option domain-name "enriq.test";
domain enriq.test
search enriq.test
nameserver 10.0.0.2
nameserver 4.4.4.4

$ vagrant ssh c1 -c "ip a show eth1; ip r"
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:5a:06:e8 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.22/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 86108sec preferred_lft 86108sec
    inet6 fe80::a00:27ff:fe5a:6e8/64 scope link
       valid_lft forever preferred_lft forever
default via 192.168.57.10 dev eth1
10.0.2.0/24 dev eth0 proto kernel scope link src 10.0.2.15
192.168.57.0/24 dev eth1 proto kernel scope link src 192.168.57.22

$ vagrant ssh printer -c "ip a show eth1; ip r"
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:aa:aa:01 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.111/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 6789sec preferred_lft 6789sec
    inet6 fe80::a00:27ff:feaa:aa01/64 scope link
       valid_lft forever preferred_lft forever
default via 192.168.57.10 dev eth1
10.0.2.0/24 dev eth0 proto kernel scope link src 10.0.2.15
192.168.57.0/24 dev eth1 proto kernel scope link src 192.168.57.111
```

### 5.3 Conectividad

```text
$ vagrant ssh c1 -c "ping -c 3 8.8.8.8"
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
64 bytes from 8.8.8.8: icmp_seq=1 ttl=115 time=12.9 ms
64 bytes from 8.8.8.8: icmp_seq=2 ttl=115 time=12.6 ms
64 bytes from 8.8.8.8: icmp_seq=3 ttl=115 time=12.6 ms

--- 8.8.8.8 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2003ms
rtt min/avg/max/mdev = 12.606/12.705/12.879/0.123 ms

$ vagrant ssh printer -c "ping -c 3 8.8.8.8"
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
64 bytes from 8.8.8.8: icmp_seq=1 ttl=115 time=12.7 ms
64 bytes from 8.8.8.8: icmp_seq=2 ttl=115 time=14.7 ms
64 bytes from 8.8.8.8: icmp_seq=3 ttl=115 time=12.5 ms

--- 8.8.8.8 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2003ms
rtt min/avg/max/mdev = 12.498/13.306/14.693/0.985 ms

$ vagrant ssh server -c "sudo iptables -t nat -L POSTROUTING -n -v"
Chain POSTROUTING (policy ACCEPT 0 packets, 0 bytes)
 pkts bytes target     prot opt in     out     source               destination
    9   700 MASQUERADE  0    --  *      eth1    192.168.57.0/24      0.0.0.0/0

$ vagrant ssh c1 -c "ping -c 3 google.com"
ping: google.com: Temporary failure in name resolution
```

El aumento de paquetes en la regla `MASQUERADE` (`3` → `9`) y el `0% packet loss` hacia `8.8.8.8` confirman que el enrutamiento y el NAT funcionan. La resolución DNS falla porque el servidor DHCP reparte los servidores DNS ficticios del enunciado (`10.0.0.2` y `4.4.4.4`).

---

## 6. Automatización con Vagrant

### 6.1 Estructura del repositorio

```text
$ git ls-files
.gitignore
Vagrantfile
doc/README.md
provision/client.sh
provision/dhcpd.conf
provision/isc-dhcp-server
provision/server.sh
```

### 6.2 `Vagrantfile` definitivo

```ruby
Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"

  config.vm.define "server" do |srv|
    srv.vm.hostname = "server"
    # eth1: red pública (bridge)
    srv.vm.network "public_network", bridge: "Realtek PCIe 2.5GbE Family Controller"
    # eth2: red interna intnet
    srv.vm.network "private_network",
                   ip: "192.168.57.10",
                   virtualbox__intnet: "intnet"
    # Ficheros de configuración del servicio DHCP y script de provisionado
    srv.vm.provision "file", source: "provision/dhcpd.conf", destination: "/tmp/dhcpd.conf"
    srv.vm.provision "file", source: "provision/isc-dhcp-server", destination: "/tmp/isc-dhcp-server"
    srv.vm.provision "shell", path: "provision/server.sh"
  end

  config.vm.define "c1" do |c1|
    c1.vm.hostname = "c1"
    # eth1: red interna intnet, IP por DHCP
    c1.vm.network "private_network",
                  type: "dhcp",
                  virtualbox__intnet: "intnet"
    c1.vm.provision "shell", path: "provision/client.sh"
  end

  config.vm.define "printer" do |printer|
    printer.vm.hostname = "printer"
    # eth1: red interna intnet, IP por DHCP con MAC fija
    printer.vm.network "private_network",
                       mac: "080027AAAA01",
                       type: "dhcp",
                       virtualbox__intnet: "intnet"
    printer.vm.provision "shell", path: "provision/client.sh"
  end
end
```

### 6.3 Validación desde cero

```text
$ vagrant destroy -f && vagrant up
...
    printer: + ip r del default via 10.0.2.2
    printer: + ip r replace default via 192.168.57.10 dev eth1
    printer: + ip r
    printer: default via 192.168.57.10 dev eth1
    printer: 10.0.2.0/24 dev eth0 proto kernel scope link src 10.0.2.15
    printer: 192.168.57.0/24 dev eth1 proto kernel scope link src 192.168.57.111

$ vagrant status
Current machine states:

server                    running (virtualbox)
c1                        running (virtualbox)
printer                   running (virtualbox)

$ vagrant ssh server -c "sudo systemctl status isc-dhcp-server --no-pager | head -n 5"
● isc-dhcp-server.service - LSB: DHCP server
     Loaded: loaded (/etc/init.d/isc-dhcp-server; generated)
     Active: active (running) since Mon 2026-12-07 16:29:04 UTC; 1min 12s ago
```

### 6.4 Reproducción del entorno

```bash
$ git clone https://github.com/nkbylocuras13-prog/DHCP-PRACTICA.git dhcp-practica
$ cd dhcp-practica
$ vagrant up
```

*(Nota: si se cambia de equipo anfitrión, actualizar el nombre de la interfaz `bridge:` en el `Vagrantfile` según `VBoxManage list bridgedifs`. Si se reinicia una VM con `vagrant reload`, reaplicar las rutas y reglas NAT volátiles mediante `vagrant provision`).*