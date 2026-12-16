# toptonf12 serves Forgejo and the binary cache next to the primary Nix builder:
# keep large builds from starving them.
{...}: {
  systemd.services.nix-daemon.serviceConfig = {
    CPUWeight = 20;
    IOWeight = 20;
    MemoryHigh = "70%";
    MemoryMax = "85%";
  };
}
