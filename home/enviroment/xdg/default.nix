{config, ...}: {
  xdg = {
    enable = true;
    mime.enable = true;
    configFile."mimeapps.list".force = true;
    cacheHome = "${config.home.homeDirectory}/.cache";
    configHome = "${config.home.homeDirectory}/.config";
    dataHome = "${config.home.homeDirectory}/.local/share";
    systemDirs = {
      config = ["${config.home.homeDirectory}/.config"];
      data = ["${config.home.homeDirectory}/.local/share" "/usr/share" "/usr/share/applications/" "/usr/local/share/applications/"];
    };
    userDirs = {
      enable = true;
      createDirectories = true;
      desktop = "${config.home.homeDirectory}/Desktop";
      documents = "${config.home.homeDirectory}/Documents";
      download = "${config.home.homeDirectory}/Downloads";
      music = "${config.home.homeDirectory}/Music";
      pictures = "${config.home.homeDirectory}/Pictures";
      videos = "${config.home.homeDirectory}/Videos";
      extraConfig = {
        XDG_SCREENSHOTS_DIR = "${config.xdg.userDirs.pictures}/Screenshots";
      };
    };
    desktopEntries = {
      firefox = {
        name = "firefox";
        genericName = "Web Browser";
        exec = "firefox %U";
        terminal = false;
        categories = ["Application" "Network" "WebBrowser"];
        settings.Keywords = "firefox;fir;web";
      };
      custom-url-handler = {
        name = "custom-url-handler";
        genericName = "Custom Url Handler";
        exec = "custom-url-handler %U";
        categories = ["Application" "Graphics" "Viewer"];
        mimeType = [
          "x-scheme-handler/http"
          "x-scheme-handler/https"
        ];
      };
      "com.rokartur.rscode" = {
        name = "RSCode";
        genericName = "Text Editor";
        comment = "Code Editing. Redefined.";
        exec = "rscode %F";
        icon = "vscodium";
        startupNotify = true;
        categories = ["Utility" "TextEditor" "Development" "IDE"];
        mimeType = ["application/x-rscode-workspace"];
        settings = {
          Keywords = "vscode;visual studio code;code;codium;rscode;";
          StartupWMClass = "com.rokartur.rscode";
        };
        actions."new-empty-window" = {
          name = "New Empty Window";
          exec = "rscode --new-window %F";
          icon = "vscodium";
        };
      };
    };
    mimeApps = {
      enable = true;
      associations = {
        added = {
          #directories
          "inode/directory" = "com.owlm.EarthFiles.desktop";
          #images
          "image/png" = "org.gnome.eog.desktop";
          "image/jpeg" = "org.gnome.eog.desktop";
          "image/gif" = "org.gnome.eog.desktop";
          "image/bmp" = "org.gnome.eog.desktop";
          "image/jpg" = "org.gnome.eog.desktop";
          "image/tiff" = "org.gnome.eog.desktop";
          "image/x-bmp" = "org.gnome.eog.desktop";
          "image/x-ico" = "org.gnome.eog.desktop";
          "image/heic" = "org.gnome.eog.desktop";
          "image/heif" = "org.gnome.eog.desktop";
          "image/webp" = "org.gnome.eog.desktop";
          #web
          "text/html" = "firefox.desktop";
          "x-scheme-handler/http" = "custom-url-handler.desktop";
          "x-scheme-handler/https" = "custom-url-handler.desktop";
          "x-scheme-handler/chrome" = "firefox.desktop";
          "x-scheme-handler/discord" = "equibop.desktop";
          "x-scheme-handler/spotify" = "spotify.desktop";
          "application/x-extension-htm" = "firefox.desktop";
          "application/x-extension-html" = "firefox.desktop";
          "application/x-extension-shtml" = "firefox.desktop";
          "application/xhtml+xml" = "firefox.desktop";
          "application/x-extension-xhtml" = "firefox.desktop";
          "application/x-extension-xht" = "firefox.desktop";
          "application/pdf" = "chromium-browser.desktop";
          #video
          "video/mp4" = "vlc.desktop";
          "video/mov" = "vlc.desktop";
          "video/x-ms-wmv" = "vlc.desktop";
          "video/quicktime" = "vlc.desktop";
          "video/vnd.avi" = "vlc.desktop";
          "video/webm" = "vlc.desktop";
          "video/mpeg" = "vlc.desktop";
          "video/x-matroska" = "vlc.desktop";
          #rscode for text etc
          "text/plain" = "com.rokartur.rscode.desktop";
          "text/x-c" = "com.rokartur.rscode.desktop";
          "text/x-c++" = "com.rokartur.rscode.desktop";
          "text/x-c++src" = "com.rokartur.rscode.desktop";
          "text/x-chdr" = "com.rokartur.rscode.desktop";
          "text/x-csrc" = "com.rokartur.rscode.desktop";
          "text/x-diff" = "com.rokartur.rscode.desktop";
          "text/x-dsrc" = "com.rokartur.rscode.desktop";
          "text/x-haskell" = "com.rokartur.rscode.desktop";
          "text/x-java" = "com.rokartur.rscode.desktop";
          "text/x-makefile" = "com.rokartur.rscode.desktop";
          "text/x-moc" = "com.rokartur.rscode.desktop";
          "text/x-pcs-gcd" = "com.rokartur.rscode.desktop";
          "text/x-perl" = "com.rokartur.rscode.desktop";
          "text/x-python" = "com.rokartur.rscode.desktop";
          "text/x-scala" = "com.rokartur.rscode.desktop";
          "text/x-scheme" = "com.rokartur.rscode.desktop";
          "text/css" = "com.rokartur.rscode.desktop";
          "application/x-shellscript" = "com.rokartur.rscode.desktop";
          "application/xml" = "com.rokartur.rscode.desktop";
          "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = "writer.desktop";
        };
        removed = {
          #workaround for cosmic files bug #1416
          mimetype1 = "foo5.desktop";
        };
      };
      defaultApplications = {
        #directories
        "inode/directory" = "com.owlm.EarthFiles.desktop";
        #images
        "image/png" = "org.gnome.eog.desktop";
        "image/jpeg" = "org.gnome.eog.desktop";
        "image/gif" = "org.gnome.eog.desktop";
        "image/bmp" = "org.gnome.eog.desktop";
        "image/jpg" = "org.gnome.eog.desktop";
        "image/tiff" = "org.gnome.eog.desktop";
        "image/x-bmp" = "org.gnome.eog.desktop";
        "image/x-ico" = "org.gnome.eog.desktop";
        "image/heic" = "org.gnome.eog.desktop";
        "image/heif" = "org.gnome.eog.desktop";
        "image/webp" = "org.gnome.eog.desktop";
        #web
        "text/html" = "firefox.desktop";
        "x-scheme-handler/http" = "custom-url-handler.desktop";
        "x-scheme-handler/https" = "custom-url-handler.desktop";
        "x-scheme-handler/chrome" = "firefox.desktop";
        "x-scheme-handler/discord" = "equibop.desktop";
        "x-scheme-handler/spotify" = "spotify.desktop";
        "application/x-extension-htm" = "firefox.desktop";
        "application/x-extension-html" = "firefox.desktop";
        "application/x-extension-shtml" = "firefox.desktop";
        "application/xhtml+xml" = "firefox.desktop";
        "application/x-extension-xhtml" = "firefox.desktop";
        "application/x-extension-xht" = "firefox.desktop";
        "application/pdf" = "chromium-browser.desktop";
        "application/gzip" = "com.owlm.EarthFiles.desktop";
        "application/x-7z-compressed" = "com.owlm.EarthFiles.desktop";
        "application/x-bzip-compressed-tar" = "com.owlm.EarthFiles.desktop";
        "application/x-bzip" = "com.owlm.EarthFiles.desktop";
        "application/x-bzip2-compressed-tar" = "com.owlm.EarthFiles.desktop";
        "application/x-bzip2" = "com.owlm.EarthFiles.desktop";
        "application/x-compressed-tar" = "com.owlm.EarthFiles.desktop";
        "application/x-lzma-compressed-tar" = "com.owlm.EarthFiles.desktop";
        "application/x-lzma" = "com.owlm.EarthFiles.desktop";
        "application/x-tar" = "com.owlm.EarthFiles.desktop";
        "application/x-xz-compressed-tar" = "com.owlm.EarthFiles.desktop";
        "application/x-xz" = "com.owlm.EarthFiles.desktop";
        "application/x-zstd-compressed-tar" = "com.owlm.EarthFiles.desktop";
        "application/zip" = "com.owlm.EarthFiles.desktop";
        "application/zstd" = "com.owlm.EarthFiles.desktop";
        #video
        "video/mp4" = "vlc.desktop";
        "video/mov" = "vlc.desktop";
        "video/x-ms-wmv" = "vlc.desktop";
        "video/quicktime" = "vlc.desktop";
        "video/vnd.avi" = "vlc.desktop";
        "video/webm" = "vlc.desktop";
        "video/mpeg" = "vlc.desktop";
        "video/x-matroska" = "vlc.desktop";
        #rscode
        "text/plain" = "com.rokartur.rscode.desktop";
        "text/x-c" = "com.rokartur.rscode.desktop";
        "text/x-c++" = "com.rokartur.rscode.desktop";
        "text/x-c++src" = "com.rokartur.rscode.desktop";
        "text/x-chdr" = "com.rokartur.rscode.desktop";
        "text/x-csrc" = "com.rokartur.rscode.desktop";
        "text/x-diff" = "com.rokartur.rscode.desktop";
        "text/x-dsrc" = "com.rokartur.rscode.desktop";
        "text/x-haskell" = "com.rokartur.rscode.desktop";
        "text/x-java" = "com.rokartur.rscode.desktop";
        "text/x-makefile" = "com.rokartur.rscode.desktop";
        "text/x-moc" = "com.rokartur.rscode.desktop";
        "text/x-pcs-gcd" = "com.rokartur.rscode.desktop";
        "text/x-perl" = "com.rokartur.rscode.desktop";
        "text/x-python" = "com.rokartur.rscode.desktop";
        "text/x-scala" = "com.rokartur.rscode.desktop";
        "text/x-scheme" = "com.rokartur.rscode.desktop";
        "text/css" = "com.rokartur.rscode.desktop";
        "text/x-shellscript" = "com.rokartur.rscode.desktop";
        "text/x-cmake" = "com.rokartur.rscode.desktop";
        "text/x-csharp" = "com.rokartur.rscode.desktop";
        "text/x-log" = "com.rokartur.rscode.desktop";
        "text/x-matlab" = "com.rokartur.rscode.desktop";
        "text/markdown" = "com.rokartur.rscode.desktop";
        "application/x-shellscript" = "com.rokartur.rscode.desktop";
        "application/xml" = "com.rokartur.rscode.desktop";
        "application/javascript" = "com.rokartur.rscode.desktop";
        "application/json" = "com.rokartur.rscode.desktop";
        "application/octet-stream" = "com.rokartur.rscode.desktop";
        "application/ovf" = "com.rokartur.rscode.desktop";
        "application/toml" = "com.rokartur.rscode.desktop";
        "application/x-docbook+xml" = "com.rokartur.rscode.desktop";
        "application/x-wine-extension-ini" = "com.rokartur.rscode.desktop";
        "application/x-yaml" = "com.rokartur.rscode.desktop";
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = "writer.desktop";
      };
    };
  };
}
