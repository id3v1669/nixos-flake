{inputs, ...}: final: prev: let
  sourceVersion = (builtins.fromTOML (builtins.readFile "${inputs.codex-src}/codex-rs/Cargo.toml")).workspace.package.version;
  # Main uses 0.0.0, but model discovery sends the compiled Cargo version.
  # Use nixpkgs' release as a compatibility baseline and identify our main build.
  version =
    if sourceVersion == "0.0.0"
    then "${prev.codex.version}-unstable.${inputs.codex-src.shortRev}"
    else sourceVersion;
  stampVersion = builtins.replaceStrings ["version = \"${sourceVersion}\""] ["version = \"${version}\""];
  cargoLockContents = stampVersion (builtins.readFile "${inputs.codex-src}/codex-rs/Cargo.lock");
  cargoLock = final.writeText "codex-Cargo.lock" cargoLockContents;
in {
  codex = prev.codex.overrideAttrs (prevAttrs: {
    inherit version;
    src = inputs.codex-src;
    buildCommit = inputs.codex-src.rev;
    sourceRoot = "source/codex-rs";

    cargoHash = null;
    cargoDeps = final.rustPlatform.importCargoLock {
      lockFileContents = cargoLockContents;
      allowBuiltinFetchGit = true;
    };

    postPatch =
      (prevAttrs.postPatch or "")
      + ''
        substituteInPlace Cargo.toml \
          --replace-fail 'version = "${sourceVersion}"' 'version = "${version}"'
        cp ${cargoLock} Cargo.lock
      '';

    buildInputs = (prevAttrs.buildInputs or []) ++ (with final; [aws-lc zstd sqlite oniguruma]);

    # mxc-sdk's build script checks its generated Windows bindings against the
    # `windows` version in the nearest Cargo.lock: its crate root, else one
    # directory up. Vendored, one directory up is codex's lock (first `windows`
    # entry 0.58, mxc's own lock has 0.62), so the check fails although the
    # bindings are fine. A lock without `windows` at the crate root skips it.
    preBuild =
      (prevAttrs.preBuild or "")
      + ''
        for d in "''${cargoDepsCopy:-/build/cargo-vendor-dir}"/mxc-sdk-*; do
          chmod u+w "$d"
          echo "# placeholder: skips mxc-sdk's windows binding check" > "$d/Cargo.lock"
        done
      '';
  });
}
