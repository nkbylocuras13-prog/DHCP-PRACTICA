Vagrant.configure("2") do |config|
  config.vm.box = "debian/bullseye64"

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
