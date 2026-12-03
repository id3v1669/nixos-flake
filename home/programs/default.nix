{
  lib,
  desk,
  ...
}: {
  imports =
    [
      ./btop
      ./fastfetch
      ./git
      ./ssh
    ]
    ++ lib.lists.optionals (desk == "desktop" || desk == "laptop" || desk == "builder") [
      ./claude-code
      ./vscodium
      ./firefox
      ./other
      ./kitty
      ./chromium
      ./wezterm
      ./minipcs
    ]
    ++ lib.lists.optionals (desk == "desktop") [
    ]
    ++ lib.lists.optionals (desk == "desktop" || desk == "laptop") [
      ./spicetify
      ./joplin
      ./obs
      ./satty
      ./wayshot
      ./discord
      ./telegram
      ./aplin
      ./fleet
    ];
}
