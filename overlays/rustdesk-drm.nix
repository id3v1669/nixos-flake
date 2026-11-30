final: prev: let
  libdrmtap = final.stdenv.mkDerivation {
    pname = "libdrmtap";
    version = "0.5.8";
    src = final.fetchFromGitHub {
      owner = "rustdesk-org";
      repo = "libdrmtap";
      rev = "95d4d74549631aa5c39461300acfd2e106583cc9";
      hash = "sha256-MOFUMlO8R84eI/oj9jjJZq0tuAaP9IZUeBd8gB8XQ+s=";
    };
    postPatch = ''
      substituteInPlace src/gpu_egl.c \
        --replace-fail '"libEGL.so.1"' '"${final.libglvnd}/lib/libEGL.so.1"' \
        --replace-fail '"libGLESv2.so.2"' '"${final.libglvnd}/lib/libGLESv2.so.2"'
    '';
    nativeBuildInputs = with final; [meson ninja pkg-config];
    buildInputs = with final; [libdrm libGL libva];
    mesonFlags = [
      "-Dhelper=disabled" # rustdesk never uses it (build.py does the same)
      "-Degl=enabled" # GPU detiling is the shipped hot path; never build the stub
    ];
  };

  rustdesk-drm = prev.rustdesk-flutter.overrideAttrs (old: {
    cargoBuildFeatures = old.cargoBuildFeatures ++ ["drm" "drm-wake"];
    postPatch =
      (old.postPatch or "")
      + ''
        # sourceRoot is source/flutter
        substituteInPlace ../libs/scrap/src/common/drmtap_dl.rs \
          --replace-fail '"/usr/lib/rustdesk/libdrmtap.so.0"' '"${libdrmtap}/lib/libdrmtap.so.0"'
        substituteInPlace ../libs/libxdo-sys-stub/src/lib.rs \
          --replace-fail '"libxdo.so.4"' '"${final.xdotool}/lib/libxdo.so.4"'
      '';
  });
in {
  inherit libdrmtap rustdesk-drm;
}
