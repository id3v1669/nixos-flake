# Let a box wedged by a GPU-reset test reboot itself. The gpu-reset label is
# advertised from here so such jobs are only accepted once the watchdog is on.
{...}: {
  systemd.settings.Manager = {
    RuntimeWatchdogSec = "30s";
    RebootWatchdogSec = "2min";
  };
  boot.kernel.sysctl = {
    "kernel.panic" = 10;
    "kernel.hardlockup_panic" = 1;
  };
  services.forgejo-runner.instances.nuc10ch.settings.runner.labels = ["gpu-reset:host"];
}
