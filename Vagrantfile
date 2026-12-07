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

  config.vm.define "c1" do |c1|
    c1.vm.hostname = "c1"
    # eth1: red interna intnet, IP por DHCP
    c1.vm.network "private_network",
                  type: "dhcp",
                  virtualbox__intnet: "intnet"
  end
end
