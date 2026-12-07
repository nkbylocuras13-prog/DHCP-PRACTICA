# DHCP. Práctica A
 
Servidor DHCP (`server`) conectado a una red pública (bridge) y a la red interna `intnet` (192.168.57.0/24), con dos clientes: `c1` (IP dinámica) y `printer` (IP fija por MAC: 192.168.57.111).
 
> Convención de este documento: cada paso lleva **el comando** y **su salida real en texto** (sin capturas). Los huecos `<pega aquí la salida>` se rellenan con lo que devuelva tu terminal.
 
Todos los comandos se ejecutan en **Git Bash** (host Windows), salvo los marcados como ejecutados dentro de la VM.
 
## Índice
 
0. [Preparación del repositorio](#0-preparación-del-repositorio)
1. [Conexión con GitHub](#1-conexión-con-github)
2. [Servidor Linux (Vagrantfile, instalación DHCP)](#2-servidor-linux) *(pendiente)*
3. [Configuración del servicio DHCP](#3-configuración-del-servicio-dhcp) *(pendiente)*
4. [Cliente c1](#4-cliente-c1) *(pendiente)*
5. [IP fija por MAC: printer](#5-ip-fija-por-mac-printer) *(pendiente)*
6. [Routing y NAT](#6-routing-y-nat) *(pendiente)*
7. [Automatización con Vagrant](#7-automatización-con-vagrant) *(pendiente)*
 
---
 
## 0. Preparación del repositorio

### 0.1 Crear el repositorio
 
`$ mkdir dhcp-practica && cd dhcp-practica
$ git init
$ git commit -m "Primer commit"`
 
Si Git pide identidad:
 
`$ git config --global user.name "Tu Nombre"
$ git config --global user.email "tu@correo.com"`
 
### 0.2 Estructura de carpetas
 
`$ mkdir doc provision
$ touch doc/README.md
$ git add .
$ git commit -m "Empezar el README"`

---
 
## 0.3. Conexión con GitHub
 
1. En GitHub: **New repository** → nombre `dhcp-practica` →  README, `.gitignore` ni licencia → **Create repository**.
2. Conectar el repositorio local y publicar `main`:
 
`$ git remote add origin https://github.com/<usuario>/dhcp-practica.git
$ git branch -M main
$ git push -u origin main`
 
3. Comprobación:
 
`$ git remote -v
$ git status`
 
Autenticación: Git Credential Manager (inicio de sesión por navegador). Alternativa: Personal Access Token con permiso `repo` en lugar de contraseña.
 
Sincronización tras cada fase:

 `$ git add .
$ git commit -m "<mensaje descriptivo>"
$ git push`
 
Si hubo cambios en remoto:
 
`$ git pull --rebase origin main
$ git push`
 
---
 
## 1. Servidor Linux

### 1.1 Vagrantfile

`Vagrant.configure("2") do |config|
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
end`

### 1.2 Comprobación de interfaces

`$ vagrant up server
$ vagrant ssh server
vagrant@server:~$ ip a
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host
       valid_lft forever preferred_lft forever
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
    link/ether 08:00:27:8d:c0:4d brd ff:ff:ff:ff:ff:ff
    altname enp0s3
    inet 10.0.2.15/24 brd 10.0.2.255 scope global dynamic eth0
       valid_lft 86379sec preferred_lft 86379sec
    inet6 fd00::a00:27ff:fe8d:c04d/64 scope global dynamic mngtmpaddr
       valid_lft 86378sec preferred_lft 14378sec
    inet6 fe80::a00:27ff:fe8d:c04d/64 scope link
       valid_lft forever preferred_lft forever
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
    link/ether 08:00:27:44:85:b6 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.68.56/22 brd 192.168.71.255 scope global dynamic eth1
       valid_lft 7182sec preferred_lft 7182sec
    inet6 fe80::a00:27ff:fe44:85b6/64 scope link
       valid_lft forever preferred_lft forever
4: eth2: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc pfifo_fast state UP group default qlen 1000
    link/ether 08:00:27:f0:c4:ab brd ff:ff:ff:ff:ff:ff
    altname enp0s9
    inet 192.168.57.10/24 brd 192.168.57.255 scope global eth2
       valid_lft forever preferred_lft forever
    inet6 fe80::a00:27ff:fef0:c4ab/64 scope link
       valid_lft forever preferred_lft forever
vagrant@server:~$ ip r
default via 10.0.2.2 dev eth0
10.0.2.0/24 dev eth0 proto kernel scope link src 10.0.2.15
192.168.57.0/24 dev eth2 proto kernel scope link src 192.168.57.10
192.168.68.0/22 dev eth1 proto kernel scope link src 192.168.68.56`

- `eth0`: NAT de Vagrant (10.0.2.15).
- `eth1`: red pública, bridge (192.168.68.56/22).
- `eth2`: red interna `intnet` (192.168.57.10/24).

### 1.3 Instalación del servicio y interfaz de escucha

`vagrant@server:~$ sudo apt-get update
vagrant@server:~$ sudo apt-get install -y isc-dhcp-server
vagrant@server:~$ sudo cp /etc/dhcp/dhcpd.conf /etc/dhcp/dhcpd.conf.bak
vagrant@server:~$ sudo sed -i 's/^INTERFACESv4=.*/INTERFACESv4="eth2"/' /etc/default/isc-dhcp-server
vagrant@server:~$ grep INTERFACES /etc/default/isc-dhcp-server
INTERFACESv4="eth2"
INTERFACESv6=""
vagrant@server:~$ sudo systemctl restart isc-dhcp-server
Job for isc-dhcp-server.service failed because the control process exited with error code.
See "systemctl status isc-dhcp-server.service" and "journalctl -xe" for details.
vagrant@server:~$ sudo systemctl status isc-dhcp-server
● isc-dhcp-server.service - LSB: DHCP server
     Loaded: loaded (/etc/init.d/isc-dhcp-server; generated)
     Active: failed (Result: exit-code) since Mon 2026-12-07 11:58:10 UTC; 38ms ago
       Docs: man:systemd-sysv-generator(8)
    Process: 2120 ExecStart=/etc/init.d/isc-dhcp-server start (code=exited, status=1/FAILURE)
        CPU: 22ms`

El servicio falla al arrancar porque todavía no hay ninguna subred declarada (se configura en el apartado 2).

`vagrant@server:~$ sudo journalctl -u isc-dhcp-server --no-pager | tail -n 15
Dec 07 11:58:08 server dhcpd[2135]: Not configured to listen on any interfaces!`

Se escucha únicamente por `eth2` para que el servidor no ofrezca direcciones en la red pública.
 
Fichero de configuración guardado en el repositorio (`provision/isc-dhcp-server`):
 
`$ vagrant ssh server -c "cat /etc/default/isc-dhcp-server" > provision/isc-dhcp-server
$ grep INTERFACES provision/isc-dhcp-server
INTERFACESv4="eth2"
INTERFACESv6=""`
 
Gateway de la red pública (se usará en el apartado de NAT):
 
`$ vagrant ssh server -c "grep routers /var/lib/dhcp/dhclient.eth1.leases"
  option routers 192.168.68.1;`
 
## 2. Configuración del servicio DHCP
 
### 2.1 Fichero `/etc/dhcp/dhcpd.conf`
 
Parámetros globales (lease por defecto de 1 día, máximo de 8 días, dominio y servidores DNS) y subred `192.168.57.0/24` con rango dinámico `.20`–`.50`:
 
`vagrant@server:~$ sudo tee /etc/dhcp/dhcpd.conf > /dev/null << 'EOF2'
default-lease-time 86400;
max-lease-time 691200;
option domain-name "enriq.test";
option domain-name-servers 10.0.0.2, 4.4.4.4;
authoritative;
 
subnet 192.168.57.0 netmask 255.255.255.0 {
  range 192.168.57.20 192.168.57.50;
  option routers 192.168.57.10;
}
EOF2`
 
- `default-lease-time 86400` = 1 día; `max-lease-time 691200` = 8 días.
- `option routers 192.168.57.10` entrega el servidor como puerta de enlace (se usa en el apartado de routing y NAT).
 
### 2.2 Verificación
 
`vagrant@server:~$ sudo dhcpd -t
Internet Systems Consortium DHCP Server 4.4.1
Copyright 2004-2018 Internet Systems Consortium.
All rights reserved.
For info, please visit https://www.isc.org/software/dhcp/
Config file: /etc/dhcp/dhcpd.conf
Database file: /var/lib/dhcp/dhcpd.leases
PID file: /var/run/dhcpd.pid`
 
La comprobación de sintaxis no devuelve errores.
 
`vagrant@server:~$ sudo systemctl restart isc-dhcp-server
vagrant@server:~$ sudo systemctl status isc-dhcp-server
● isc-dhcp-server.service - LSB: DHCP server
     Loaded: loaded (/etc/init.d/isc-dhcp-server; generated)
     Active: active (running) since Mon 2026-12-07 12:10:45 UTC; 12ms ago
       Docs: man:systemd-sysv-generator(8)
    Process: 2209 ExecStart=/etc/init.d/isc-dhcp-server start (code=exited, status=0/SUCCESS)
      Tasks: 4 (limit: 510)
     Memory: 4.6M
        CPU: 38ms
     CGroup: /system.slice/isc-dhcp-server.service
             └─2224 /usr/sbin/dhcpd -4 -q -cf /etc/dhcp/dhcpd.conf eth2
 
Dec 07 12:10:43 server systemd[1]: Starting LSB: DHCP server...
Dec 07 12:10:43 server isc-dhcp-server[2209]: Launching IPv4 server only.
Dec 07 12:10:43 server dhcpd[2224]: Wrote 0 leases to leases file.
Dec 07 12:10:43 server dhcpd[2224]: Server starting service.
Dec 07 12:10:45 server isc-dhcp-server[2209]: Starting ISC DHCPv4 server: dhcpd.
Dec 07 12:10:45 server systemd[1]: Started LSB: DHCP server.`
 
El servicio está `active (running)` y `dhcpd` escucha solo en `eth2`.
 
`vagrant@server:~$ sudo ss -lun
State                Recv-Q               Send-Q                             Local Address:Port                              Peer Address:Port               Process
UNCONN               0                    0                                        0.0.0.0:67                                     0.0.0.0:*
UNCONN               0                    0                                      127.0.0.1:323                                    0.0.0.0:*
UNCONN               0                    0                                        0.0.0.0:68                                     0.0.0.0:*
UNCONN               0                    0                                        0.0.0.0:68                                     0.0.0.0:*
UNCONN               0                    0                                          [::1]:323                                       [::]:*
`
 
El puerto UDP **67** es el del servidor DHCP. Los puertos 68 son los clientes DHCP de las interfaces `eth0` y `eth1` de la propia VM, y el 323 es el servicio de hora.
 
`$ vagrant ssh server -c "cat /etc/dhcp/dhcpd.conf" > provision/dhcpd.conf
$ cat provision/dhcpd.conf
enriq@DESKTOP-T1K0880 UCRT64 ~/dhcp-practica (main)
$ vagrant ssh server -c "cat /etc/dhcp/dhcpd.conf" > provision/dhcpd.conf

enriq@DESKTOP-T1K0880 UCRT64 ~/dhcp-practica (main)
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
`
 
## 3. Cliente c1
 
## 3. Cliente c1
 
`c1` es una segunda VM conectada únicamente a la red interna `intnet`, con la interfaz `eth1` configurada como cliente DHCP (ver `Vagrantfile`, apartado 1.1):
 
`config.vm.define "c1" do |c1|
    c1.vm.hostname = "c1"
    # eth1: red interna intnet, IP por DHCP
    c1.vm.network "private_network",
                  type: "dhcp",
                  virtualbox__intnet: "intnet"
  end`
 
### 3.1 Configuración de red obtenida
 
`$ vagrant up c1
$ vagrant ssh c1
vagrant@c1:~$ cat /etc/os-release | head -n 2
PRETTY_NAME="Debian GNU/Linux 12 (bookworm)"
NAME="Debian GNU/Linux"
vagrant@c1:~$ ip a
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host noprefixroute
       valid_lft forever preferred_lft forever
2: eth0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:8d:c0:4d brd ff:ff:ff:ff:ff:ff
    altname enp0s3
    inet 10.0.2.15/24 brd 10.0.2.255 scope global dynamic eth0
       valid_lft 86303sec preferred_lft 86303sec
    inet6 fd00::a00:27ff:fe8d:c04d/64 scope global dynamic mngtmpaddr
       valid_lft 86301sec preferred_lft 14301sec
    inet6 fe80::a00:27ff:fe8d:c04d/64 scope link
       valid_lft forever preferred_lft forever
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
192.168.57.0/24 dev eth1 proto kernel scope link src 192.168.57.20`
 
`c1` ha obtenido `192.168.57.20/24` en `eth1`, la primera dirección del rango dinámico `.20`–`.50`. La ruta por defecto sigue siendo la de la NAT de Vagrant (`eth0`); se cambiará en el apartado de routing.
 
### 3.2 Liberar y renovar la IP
 
Al ejecutar `ifup eth1`, Debian arranca su propio cliente `dhclient` para esa interfaz. Se puede ver con `ps`, y su fichero PID es `/run/dhclient.eth1.pid`:
 
`vagrant@c1:~$ sudo pkill dhclient
vagrant@c1:~$ sudo ip addr flush dev eth1
vagrant@c1:~$ sudo ifdown --force eth1
Killed old client process
Internet Systems Consortium DHCP Client 4.4.3-P1
Copyright 2004-2022 Internet Systems Consortium.
All rights reserved.
For info, please visit https://www.isc.org/software/dhcp/
 
Listening on LPF/eth1/08:00:27:2e:d9:14
Sending on   LPF/eth1/08:00:27:2e:d9:14
Sending on   Socket/fallback
DHCPRELEASE of 192.168.57.20 on eth1 to 192.168.57.10 port 67
vagrant@c1:~$ sudo ifup eth1
Internet Systems Consortium DHCP Client 4.4.3-P1
Copyright 2004-2022 Internet Systems Consortium.
All rights reserved.
For info, please visit https://www.isc.org/software/dhcp/
 
Listening on LPF/eth1/08:00:27:2e:d9:14
Sending on   LPF/eth1/08:00:27:2e:d9:14
Sending on   Socket/fallback
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 8
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 13
DHCPOFFER of 192.168.57.20 from 192.168.57.10
DHCPREQUEST for 192.168.57.20 on eth1 to 255.255.255.255 port 67
DHCPACK of 192.168.57.20 from 192.168.57.10
bound to 192.168.57.20 -- renewal in 41575 seconds.
RTNETLINK answers: No such process
vagrant@c1:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:2e:d9:14 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.20/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 86315sec preferred_lft 86315sec
    inet6 fe80::a00:27ff:fe2e:d914/64 scope link
       valid_lft forever preferred_lft forever
vagrant@c1:~$ ps aux | grep [d]hclient
root        1564  0.0  0.7   5868  3524 ?        Ss   12:37   0:00 dhclient -4 -v -i -pf /run/dhclient.eth1.pid -lf /var/lib/dhcp/dhclient.eth1.leases -I -df /var/lib/dhcp/dhclient6.eth1.leases eth1`
 
(`RTNETLINK answers: No such process` es un aviso inofensivo de `ifup`.)
 
Liberación y renovación manual con `dhclient`, indicando el fichero PID del cliente activo:
 
`vagrant@c1:~$ ls /run/dhclient*
/run/dhclient.eth0.pid  /run/dhclient.eth1.pid  /run/dhclient.pid
vagrant@c1:~$ sudo dhclient -v -r -pf /run/dhclient.eth1.pid eth1
Killed old client process
Internet Systems Consortium DHCP Client 4.4.3-P1
Copyright 2004-2022 Internet Systems Consortium.
All rights reserved.
For info, please visit https://www.isc.org/software/dhcp/
 
Listening on LPF/eth1/08:00:27:2e:d9:14
Sending on   LPF/eth1/08:00:27:2e:d9:14
Sending on   Socket/fallback
DHCPRELEASE of 192.168.57.21 on eth1 to 192.168.57.10 port 67
vagrant@c1:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:2e:d9:14 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet6 fe80::a00:27ff:fe2e:d914/64 scope link
       valid_lft forever preferred_lft forever
vagrant@c1:~$ sudo dhclient -v eth1
Internet Systems Consortium DHCP Client 4.4.3-P1
Copyright 2004-2022 Internet Systems Consortium.
All rights reserved.
For info, please visit https://www.isc.org/software/dhcp/
 
Listening on LPF/eth1/08:00:27:2e:d9:14
Sending on   LPF/eth1/08:00:27:2e:d9:14
Sending on   Socket/fallback
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 5
DHCPOFFER of 192.168.57.21 from 192.168.57.10
DHCPREQUEST for 192.168.57.21 on eth1 to 255.255.255.255 port 67
DHCPACK of 192.168.57.21 from 192.168.57.10
bound to 192.168.57.21 -- renewal in 36860 seconds.
vagrant@c1:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:2e:d9:14 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.21/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 86400sec preferred_lft 86400sec
    inet6 fe80::a00:27ff:fe2e:d914/64 scope link
       valid_lft forever preferred_lft forever`
 
Tras la liberación (`DHCPRELEASE`) `eth1` se queda sin dirección IPv4. Al renovar, el ciclo `DHCPDISCOVER` → `DHCPOFFER` → `DHCPREQUEST` → `DHCPACK` termina con una nueva IP del rango (`192.168.57.21`).
 
**Nota:** si se lanza `dhclient` a mano mientras el cliente de `ifup` sigue activo en la misma interfaz, `eth1` acaba con dos IPs (`.20` y `.21`) porque hay dos clientes DHCP pidiendo a la vez. Por eso se parte de un único cliente y se libera usando su fichero PID.
 
### 3.3 Mensajes DHCP en el servidor
 
Esta imagen de Debian 12 no escribe `/var/log/syslog`, así que se consulta el registro del servicio con `journalctl` (equivale a `grep dhcpd /var/log/syslog`):
 
`$ vagrant ssh server -c "sudo journalctl -u isc-dhcp-server --no-pager | grep -E 'DHCP(DISCOVER|OFFER|REQUEST|ACK|RELEASE)'"
Dec 07 12:33:38 server dhcpd[2010]: DHCPDISCOVER from 08:00:27:2e:d9:14 via eth2
Dec 07 12:33:39 server dhcpd[2010]: DHCPOFFER on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:33:39 server dhcpd[2010]: DHCPREQUEST for 192.168.57.20 (192.168.57.10) from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:33:39 server dhcpd[2010]: DHCPACK on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:35:44 server dhcpd[2010]: DHCPRELEASE of 192.168.57.20 from 08:00:27:2e:d9:14 (c1) via eth2 (found)
Dec 07 12:35:51 server dhcpd[2010]: DHCPDISCOVER from 08:00:27:2e:d9:14 via eth2
Dec 07 12:35:52 server dhcpd[2010]: DHCPOFFER on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:35:52 server dhcpd[2010]: DHCPREQUEST for 192.168.57.20 (192.168.57.10) from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:35:52 server dhcpd[2010]: DHCPACK on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:35:52 server dhcpd[2010]: DHCPDISCOVER from 08:00:27:2e:d9:14 via eth2
Dec 07 12:35:53 server dhcpd[2010]: DHCPOFFER on 192.168.57.21 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:35:53 server dhcpd[2010]: DHCPREQUEST for 192.168.57.21 (192.168.57.10) from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:35:53 server dhcpd[2010]: DHCPACK on 192.168.57.21 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:17 server dhcpd[2010]: DHCPDISCOVER from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:17 server dhcpd[2010]: DHCPOFFER on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:17 server dhcpd[2010]: DHCPREQUEST for 192.168.57.20 (192.168.57.10) from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:17 server dhcpd[2010]: DHCPACK on 192.168.57.20 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:21 server dhcpd[2010]: DHCPRELEASE of 192.168.57.21 from 08:00:27:2e:d9:14 (c1) via eth2 (found)
Dec 07 12:37:21 server dhcpd[2010]: DHCPDISCOVER from 08:00:27:2e:d9:14 via eth2
Dec 07 12:37:22 server dhcpd[2010]: DHCPOFFER on 192.168.57.21 to 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:22 server dhcpd[2010]: DHCPREQUEST for 192.168.57.21 (192.168.57.10) from 08:00:27:2e:d9:14 (c1) via eth2
Dec 07 12:37:22 server dhcpd[2010]: DHCPACK on 192.168.57.21 to 08:00:27:2e:d9:14 (c1) via eth2`
 
Todas las direcciones ofrecidas están dentro del rango `192.168.57.20`–`192.168.57.50` y la MAC (`08:00:27:2e:d9:14`) es la de `c1`.
 
### 3.4 Base de datos de leases
 
`$ vagrant ssh server -c "sudo cat /var/lib/dhcp/dhcpd.leases"
# The format of this file is documented in the dhcpd.leases(5) manual page.
# This lease file was written by isc-dhcp-4.4.3-P1
 
# authoring-byte-order entry is generated, DO NOT DELETE
authoring-byte-order little-endian;
 
server-duid "\000\001\000\0012\251b\332\010\000'\356\037\261";
 
lease 192.168.57.20 {
  starts 1 2026/12/07 12:33:39;
  ends 2 2026/12/08 12:33:39;
  cltt 1 2026/12/07 12:33:39;
  binding state active;
  next binding state free;
  rewind binding state free;
  hardware ethernet 08:00:27:2e:d9:14;
  uid "\377'.\331\024\000\001\000\0012\251d\"\010\000'.\331\024";
  client-hostname "c1";
}
lease 192.168.57.20 {
  starts 1 2026/12/07 12:33:39;
  ends 1 2026/12/07 12:35:44;
  tstp 1 2026/12/07 12:35:44;
  cltt 1 2026/12/07 12:33:39;
  binding state free;
  hardware ethernet 08:00:27:2e:d9:14;
  uid "\377'.\331\024\000\001\000\0012\251d\"\010\000'.\331\024";
}
lease 192.168.57.20 {
  starts 1 2026/12/07 12:35:52;
  ends 2 2026/12/08 12:35:52;
  cltt 1 2026/12/07 12:35:52;
  binding state active;
  next binding state free;
  rewind binding state free;
  hardware ethernet 08:00:27:2e:d9:14;
  uid "\377'.\331\024\000\001\000\0012\251d\"\010\000'.\331\024";
  client-hostname "c1";
}
lease 192.168.57.21 {
  starts 1 2026/12/07 12:35:53;
  ends 2 2026/12/08 12:35:53;
  cltt 1 2026/12/07 12:35:53;
  binding state active;
  next binding state free;
  rewind binding state free;
  hardware ethernet 08:00:27:2e:d9:14;
  client-hostname "c1";
}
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
}`
 
El fichero es un historial: cada cambio de estado de un lease añade una entrada. Se ve que `192.168.57.20` pasó a `free` al hacer `DHCPRELEASE` (12:35:44) y volvió a asignarse, y que `192.168.57.21` pasó a `free` al liberarse (12:37:21) y se asignó de nuevo. La duración del lease es de un día (`starts`/`ends` separados 24 h), como indica `default-lease-time 86400`.
 
### 3.5 Evidencia guardada en el repositorio
 
`$ vagrant ssh server -c "sudo cat /var/lib/dhcp/dhcpd.leases" > doc/dhcpd.leases.txt
$ vagrant ssh server -c "sudo journalctl -u isc-dhcp-server --no-pager | grep -E 'DHCP(DISCOVER|OFFER|REQUEST|ACK|RELEASE)'" > doc/dhcp-log.txt`
 
## 4. IP fija por MAC: printer
 
## 4. IP fija por MAC: printer
 
`printer` es una tercera VM en `intnet` que debe recibir siempre `192.168.57.111`, con un lease por defecto de 2 horas. El resto de clientes (`c1`) sigue usando el rango dinámico sin cambios.
 
### 4.1 Configuración
 
En el `Vagrantfile` se fija la MAC de `printer` (sin separadores, formato de VirtualBox) para poder usarla en el DHCP:
 `
  config.vm.define "printer" do |printer|
    printer.vm.hostname = "printer"
    # eth1: red interna intnet, IP por DHCP con MAC fija
    printer.vm.network "private_network",
                       mac: "080027AAAA01",
                       type: "dhcp",
                       virtualbox__intnet: "intnet"
  end`
 
En el servidor se añade un bloque `host` a `/etc/dhcp/dhcpd.conf`. La MAC va con los pares separados por `:`. El lease de 2 horas son 7200 segundos. El resto del fichero no cambia:
 
`vagrant@server:~$ sudo tee /etc/dhcp/dhcpd.conf > /dev/null << 'EOF2'
default-lease-time 86400;
max-lease-time 691200;
option domain-name "enriq.test";
option domain-name-servers 10.0.0.2, 4.4.4.4;
authoritative;
 
subnet 192.168.57.0 netmask 255.255.255.0 {
  range 192.168.57.20 192.168.57.50;
  option routers 192.168.57.10;
}
 
host printer {
  hardware ethernet 08:00:27:aa:aa:01;
  fixed-address 192.168.57.111;
  default-lease-time 7200;
}
EOF2`
 
La IP `.111` está fuera del rango dinámico (`.20`–`.50`), así que ningún otro cliente puede recibirla.
 
### 4.2 Verificación del servicio
 
`vagrant@server:~$ sudo dhcpd -t
vagrant@server:~$ sudo systemctl restart isc-dhcp-server
vagrant@server:~$ sudo systemctl status isc-dhcp-server
vagrant@server:~$ sudo ss -lun
 
Configuración guardada en el repositorio:
 
`$ vagrant ssh server -c "cat /etc/dhcp/dhcpd.conf" > provision/dhcpd.conf
$ cat provision/dhcpd.conf`
 
### 4.3 Comprobación en el cliente printer
 
Al arrancar la VM, `printer` recibe la IP reservada. El `valid_lft` de 7200 s corresponde al lease de 2 horas (el de `c1` es de 86400 s):
 
`$ vagrant up printer
$ vagrant ssh printer
vagrant@printer:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:aa:aa:01 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.111/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 7167sec preferred_lft 7167sec
    inet6 fe80::a00:27ff:feaa:aa01/64 scope link
       valid_lft forever preferred_lft forever`
 
Liberar la IP (`ifdown`, que envía `DHCPRELEASE`) y renovarla (`ifup`):
 
`vagrant@printer:~$ sudo ifdown eth1
Killed old client process
Internet Systems Consortium DHCP Client 4.4.3-P1
Copyright 2004-2022 Internet Systems Consortium.
All rights reserved.
For info, please visit https://www.isc.org/software/dhcp/
 
Listening on LPF/eth1/08:00:27:aa:aa:01
Sending on   LPF/eth1/08:00:27:aa:aa:01
Sending on   Socket/fallback
DHCPRELEASE of 192.168.57.111 on eth1 to 192.168.57.10 port 67
vagrant@printer:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST> mtu 1500 qdisc fq_codel state DOWN group default qlen 1000
    link/ether 08:00:27:aa:aa:01 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
vagrant@printer:~$ sudo ifup eth1
Internet Systems Consortium DHCP Client 4.4.3-P1
Copyright 2004-2022 Internet Systems Consortium.
All rights reserved.
For info, please visit https://www.isc.org/software/dhcp/
 
Listening on LPF/eth1/08:00:27:aa:aa:01
Sending on   LPF/eth1/08:00:27:aa:aa:01
Sending on   Socket/fallback
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 5
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 9
DHCPOFFER of 192.168.57.111 from 192.168.57.10
DHCPREQUEST for 192.168.57.111 on eth1 to 255.255.255.255 port 67
DHCPACK of 192.168.57.111 from 192.168.57.10
bound to 192.168.57.111 -- renewal in 3237 seconds.
RTNETLINK answers: No such process
vagrant@printer:~$ ip a show eth1
3: eth1: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc fq_codel state UP group default qlen 1000
    link/ether 08:00:27:aa:aa:01 brd ff:ff:ff:ff:ff:ff
    altname enp0s8
    inet 192.168.57.111/24 brd 192.168.57.255 scope global dynamic eth1
       valid_lft 7200sec preferred_lft 7200sec
    inet6 fe80::a00:27ff:feaa:aa01/64 scope link
       valid_lft forever preferred_lft forever`
 
Segundo ciclo de liberación y renovación, con el mismo resultado:
 
`vagrant@printer:~$ sudo ifdown eth1
Killed old client process
...
DHCPRELEASE of 192.168.57.111 on eth1 to 192.168.57.10 port 67
vagrant@printer:~$ sudo ifup eth1
...
DHCPDISCOVER on eth1 to 255.255.255.255 port 67 interval 6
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
       valid_lft forever preferred_lft forever`
 
Tras cada renovación, `printer` vuelve a obtener `192.168.57.111`, siempre con la misma MAC.
 
### 4.4 Mensajes en el servidor
 
`$ vagrant ssh server -c "sudo journalctl -u isc-dhcp-server --no-pager | grep -i 'aa:aa:01'"
Dec 07 12:46:55 server dhcpd[2148]: DHCPDISCOVER from 08:00:27:aa:aa:01 via eth2
Dec 07 12:46:55 server dhcpd[2148]: DHCPOFFER on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2
Dec 07 12:46:55 server dhcpd[2148]: DHCPREQUEST for 192.168.57.111 (192.168.57.10) from 08:00:27:aa:aa:01 via eth2
Dec 07 12:46:55 server dhcpd[2148]: DHCPACK on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:37 server dhcpd[2148]: DHCPRELEASE of 192.168.57.111 from 08:00:27:aa:aa:01 via eth2 (not found)
Dec 07 12:47:42 server dhcpd[2148]: DHCPDISCOVER from 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:42 server dhcpd[2148]: DHCPOFFER on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:42 server dhcpd[2148]: DHCPREQUEST for 192.168.57.111 (192.168.57.10) from 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:42 server dhcpd[2148]: DHCPACK on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:52 server dhcpd[2148]: DHCPRELEASE of 192.168.57.111 from 08:00:27:aa:aa:01 via eth2 (not found)
Dec 07 12:47:58 server dhcpd[2148]: DHCPDISCOVER from 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:58 server dhcpd[2148]: DHCPOFFER on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:58 server dhcpd[2148]: DHCPREQUEST for 192.168.57.111 (192.168.57.10) from 08:00:27:aa:aa:01 via eth2
Dec 07 12:47:58 server dhcpd[2148]: DHCPACK on 192.168.57.111 to 08:00:27:aa:aa:01 via eth2`
 
El servidor ofrece `192.168.57.111` al cliente con la MAC `08:00:27:aa:aa:01` en todas las ocasiones.
 
**Nota:** `DHCPRELEASE ... (not found)` y la ausencia de `192.168.57.111` en `/var/lib/dhcp/dhcpd.leases` son normales. Las direcciones declaradas con `fixed-address` en un bloque `host` son una reserva estática y `dhcpd` no las registra como leases dinámicos:

`$ vagrant ssh server -c "sudo grep -A 11 'lease 192.168.57.111' /var/lib/dhcp/dhcpd.leases"
(sin salida)
$ vagrant ssh server -c "grep -A 4 'host printer' /etc/dhcp/dhcpd.conf"
(sin salida)`
 
### 4.5 El resto de clientes no cambia
 
`c1` sigue recibiendo una dirección del rango dinámico, no la reservada:
 
`vagrant@c1:~$ sudo ifdown eth1
vagrant@c1:~$ sudo ifup eth1
vagrant@c1:~$ ip a show eth1`
 
## 5. Routing y NAT
 
*(pendiente)*
 
## 6. Automatización con Vagrant
 
*(pendiente)*
