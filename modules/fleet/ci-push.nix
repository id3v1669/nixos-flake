# Where CI outputs land on toptonf12. ci-push is NOT a trusted Nix user: the
# daemon accepts a copied path only if a key in keys.builderSignKeys signed it.
{
  config,
  lib,
  pkgs,
  ...
}: let
  keys = import ./keys.nix;
  gate = pkgs.writeShellApplication {
    name = "ci-push-gate";
    runtimeInputs = [config.nix.package pkgs.coreutils pkgs.findutils];
    text = builtins.readFile ./ci-root.sh;
  };
in {
  users.groups.ci-push = {};
  users.users.ci-push = {
    isSystemUser = true;
    group = "ci-push";
    useDefaultShell = true;
    openssh.authorizedKeys.keys =
      map (k: ''restrict,command="${lib.getExe gate}" ${k}'') (lib.attrValues keys.ciPushKeys);
  };
  nix.settings.extra-trusted-public-keys = lib.attrValues keys.builderSignKeys;
  systemd.tmpfiles.rules = ["d /nix/var/nix/gcroots/ci 0755 ci-push ci-push -"];
}
