{
  config,
  inputs,
  pkgs,
  ...
}: let
  rscode = inputs.rscode.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
    postFixup =
      (old.postFixup or "")
      + ''
        rm $out/bin/rscode
        makeWrapper $out/lib/rscode/bin/rscode $out/bin/rscode \
          --add-flags "--user-data-dir ${config.xdg.configHome}/RSCode" \
          --add-flags "--extensions-dir ${config.home.homeDirectory}/.rscode/extensions"

        seti=$out/lib/rscode/resources/app/extensions/theme-seti/icons
        cp ${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg $seti/nix.svg
        jq '.iconDefinitions._nix = {iconPath: "./nix.svg"} | .fileExtensions.nix = "_nix"' \
          $seti/vs-seti-icon-theme.json > seti.json
        mv seti.json $seti/vs-seti-icon-theme.json
      '';
  });
in {
  imports = [
    (import "${inputs.home-manager}/modules/programs/vscode/mkVscodeModule.nix" {
      modulePath = ["programs" "rscode"];
      name = "RSCode";
      packageName = "rscode";
      nameShort = "RSCode";
      dataFolderName = ".rscode";
    })
  ];
  fonts.fontconfig.enable = true;
  home.packages = with pkgs; [
    bash-language-server
    nerd-fonts.terminess-ttf
    nerd-fonts.symbols-only
    nerd-fonts.cousine
    nerd-fonts.iosevka
    nerd-fonts.jetbrains-mono
    nerd-fonts.im-writing
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    nerd-fonts.profont
    nerd-fonts.departure-mono
    nerd-fonts.daddy-time-mono
    nerd-fonts.proggy-clean-tt
    liberation_ttf
    fira-code
    nerd-fonts._0xproto
    fira-code-symbols
    mplus-outline-fonts.githubRelease
    proggyfonts
    rust-analyzer
  ];
  programs.rscode = {
    enable = true;
    package = rscode;
    mutableExtensionsDir = true;

    profiles.default = {
      extensions = with pkgs.vscode-extensions;
        [
          mads-hartmann.bash-ide-vscode
          skyapps.fish-vscode
          dotjoshjohnson.xml
          davidanson.vscode-markdownlint
          ms-vscode.makefile-tools
          (rust-lang.rust-analyzer.overrideAttrs (final: _: {
            version = "0.3.3154";
            src = pkgs.fetchurl {
              name = "rust-lang-rust-analyzer.vsix";
              url = "https://rust-lang.gallery.vsassets.io/_apis/public/gallery/publisher/rust-lang/extension/rust-analyzer/${final.version}/assetbyname/Microsoft.VisualStudio.Services.VSIXPackage";
              hash = "sha256-KoSrd2QD72J03tXjBmHUENJ+WQl4J4bM3BvsBw6SlhY=";
            };
          }))
          fill-labs.dependi
        ]
        ++ pkgs.vscode-utils.extensionsFromVscodeMarketplace [
          {
            name = "nix-ide";
            publisher = "jnoortheen";
            version = "0.5.13";
            hash = "sha256-0pMMnYFX+Ghs42Tvfcv9QqwhrEhCjIa7+6xJ51Fa0Dk=";
          }
          {
            name = "rust-syntax";
            publisher = "dustypomerleau";
            version = "0.6.1";
            hash = "sha256-o9iXPhwkimxoJc1dLdaJ8nByLIaJSpGX/nKELC26jGU=";
          }
          {
            name = "htmlnormalizer";
            publisher = "komiyamma";
            version = "0.9.11";
            hash = "sha256-jpMmSS8BwbvjPYriHQP67OO31OWj8qH/HJvSHRrpO4s=";
          }
          {
            name = "surrealql";
            publisher = "surrealdb";
            version = "0.4.7";
            hash = "sha256-UFAyh4ZCyTsQ2wSRBJmojiRbrcgEwz8HzeGeAwlZhBI=";
          }
          {
            name = "tombi";
            publisher = "tombi-toml";
            version = "1.12.0";
            arch = "linux-x64";
            hash = "sha256-W2vBSymyQPRId9XM9ze445TYK5nXebHo8RoaEynE9Lo=";
          }
        ];
    };
  };
}
