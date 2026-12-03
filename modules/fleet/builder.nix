{
  config,
  lib,
  ...
}: let
  keys = import ./keys.nix;
  restricted = k: ''restrict,command="${config.nix.package}/bin/nix-daemon --stdio" ${k}'';
in {
  users.groups.nixbuilder = {};
  users.users.nixbuilder = {
    isSystemUser = true;
    group = "nixbuilder";
    useDefaultShell = true;
    openssh.authorizedKeys.keys = map restricted (lib.attrValues keys.builderKeys);
  };
  nix.settings.trusted-users = ["nixbuilder"];
}
