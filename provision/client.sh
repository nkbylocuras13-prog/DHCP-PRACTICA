#!/bin/bash
# Provisionado de los clientes (c1 y printer): el servidor DHCP es su gateway
set -eux
ip r del default via 10.0.2.2 || true
ip r replace default via 192.168.57.10 dev eth1
ip r
