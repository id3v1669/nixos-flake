{
  lib,
  pkgs,
  ...
}: let
  topton-fan = pkgs.rustPlatform.buildRustPackage {
    pname = "topton-fan";
    version = "0.1.0";
    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [./Cargo.toml ./Cargo.lock ./src];
    };
    cargoLock.lockFile = ./Cargo.lock;
    meta.mainProgram = "topton-fan";
  };
in {
  systemd.services.topton-fan = {
    description = "Topton F12 fan curve";
    wantedBy = ["multi-user.target"];
    unitConfig.StartLimitIntervalSec = 0;
    serviceConfig = {
      ExecStart = lib.getExe topton-fan;
      Restart = "on-failure";
      RestartSec = 5;
      RestartPreventExitStatus = 3;
      RuntimeDirectory = "topton-fan";
      CPUWeight = 1000;
      CapabilityBoundingSet = ["CAP_SYS_RAWIO"];
      SystemCallFilter = ["@system-service" "@raw-io"];
      SystemCallArchitectures = "native";
      NoNewPrivileges = true;
      PrivateNetwork = true;
      PrivateTmp = true;
      ProtectHome = true;
    };
  };
}
