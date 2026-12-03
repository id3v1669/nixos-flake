pkgs:
pkgs.writeText "fleet-allowed-signers" (pkgs.lib.concatStrings (pkgs.lib.mapAttrsToList
  (name: key: "${name} namespaces=\"fleet-targets\" ${key}\n")
  (import ./keys.nix).builderKeys))
