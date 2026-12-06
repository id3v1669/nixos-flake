{inputs}: final: prev: {
  joplin-desktop = prev.joplin-desktop.override {
    electron = inputs.nixpkgs.legacyPackages.${final.stdenv.hostPlatform.system}.electron_43;
  };
}
