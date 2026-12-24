final: pkgs: {
  nvidia-vaapi-driver =
    if pkgs.stdenv.hostPlatform.isx86_64
    then
      pkgs.nvidia-vaapi-driver.overrideAttrs (old: {
        version = "0.0.19-nvenc-96bc140";
        src = pkgs.fetchFromGitHub {
          owner = "ntoskrnl7";
          repo = "nvidia-vaapi-driver";
          rev = "96bc140d3ef71c158ecf563554903fe53f438e0a";
          hash = "sha256-aCQbHppB5Ld/j/TCShJocQs3hJhdpP2I1nzSKJRr6sM=";
        };
        # the encode branch needs ffnvcodec >= 13.0.19 (nixpkgs builds this package against 11.x)
        buildInputs =
          (builtins.filter (p: (p.pname or "") != "nv-codec-headers") old.buildInputs)
          ++ [pkgs.nv-codec-headers-13];
      })
    else pkgs.nvidia-vaapi-driver;
}
