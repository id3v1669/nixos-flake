{
  cachePort = 5080;
  publisherKeys = {
    toptonf12 = "fleet-toptonf12-1:kvmTLSVPwjd+DAT78jMix3Ue7Vx7UG6j0cb4HcEs+4w=";
    msigf66 = "fleet-msigf66-1:BFDnDPkbZ6SKyo/68WaBOZLdpUK/AreajfaakMRCsjs=";
  };
  builderKeys = {
    toptonf12 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIfoVwhjw/7xHKbYepGY3CtQi68MZ+MHlhg8LgOs2uJ6";
    msigf66 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJFMMh4seF9IKHhwbUYoEzeeikWbUkDWtFnELPydORZv";
  };
  # Public key the binary cache on toptonf12 signs everything it serves with, so
  # CI builds can be reused (secret: secrets/toptonf12/fleet.enc.yaml, ci_cache_key).
  # Deliberately not a publisher key: it must never vouch for a fleet update, so
  # only msigf66 trusts it. null = the cache does not sign.
  ciCacheKey = null; # "ci-toptonf12-1:..."
  # Nix signing keys of boxes that push CI outputs into toptonf12's store
  # (nix key convert-secret-to-public). The matching secret lives in
  # secrets/<host>/fleet.enc.yaml as sign_key. Empty = nothing trusted.
  builderSignKeys = {
    # nuc10ch = "nuc10ch-builder-1:...";
  };
  # SSH public keys allowed to log in as ci-push on toptonf12. Empty = no access.
  ciPushKeys = {
    # nuc10ch = "ssh-ed25519 ...";
  };
  hostKeys = {
    toptonf12 = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAqYdJBZrcotJ1pE34vEkO+KfiKLHJlhTrb8w/MwqRhs";
    nuc10ch = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEvjPy3x1Edoec7BurBPTWQN2xlTUfXQvJq/cwFEoJK/";
  };
}
