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
 
*(pendiente)*
 
Commit previsto: `Feat: Install DHCP service and configure network interfaces`
 
## 2. Configuración del servicio DHCP
 
*(pendiente)*
 
Commit previsto: `feat: Configure dynamic range subnet and successfully start DHCP service`
 
## 3. Cliente c1
 
*(pendiente)*
 
Commit previsto: `Docs: Verify dynamic lease generation for client c1`
 
## 4. IP fija por MAC: printer
 
*(pendiente)*
 
Commit previsto: `Feat: Implement static MAC-based IP reservation for printer`
 
## 5. Routing y NAT
 
*(pendiente)*
 
## 6. Automatización con Vagrant
 
*(pendiente)*
