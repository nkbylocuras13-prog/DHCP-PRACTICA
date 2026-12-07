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
