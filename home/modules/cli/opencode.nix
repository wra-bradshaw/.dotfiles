{
  config,
  pkgs,
  lib,
  ...
}:
{
  programs.opencode = {
    enable = true;
    extraPackages =
      with pkgs;
      [
        nodejs
        opencode-browse
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
        karagoz-mcp
      ];
    cli = {
      theme.name = "system";
      diffs.wrap = "word";
      session = {
        sidebar = "auto";
        scrollbar = false;
        thinking = "hide";
      };
      animations = true;
      tabs.mode = "off";
    };
    context = ''
      Always write math in LaTeX. Inline math is written inline in `\( ... \)`. Display/block level math is written in `$$ ... $$` on _its own new line_.
    '';
    settings = {
      mcp = {
        browse = {
          type = "local";
          command = [
            "${pkgs.opencode-browse}/bin/browse"
            "mcp"
          ];
          environment = {
            OPENCODE_BROWSER_AUTO_UPDATE = "off";
          };
          enabled = true;
        };
        hark = {
          type = "remote";
          url = "https://hark.fyi/mcp";
        };
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        karagoz = {
          type = "local";
          command = [
            "${pkgs.karagoz-mcp}/bin/karagoz"
            "mcp"
          ];
          enabled = true;
        };
      };
    };
  };

  home.sessionVariables.OPENCODE_BROWSER_AUTO_UPDATE = "off";

  xdg.configFile."opencode/plugins/opencode-antigravity-acp".source = pkgs.opencode-antigravity-acp;

  services.opencode-serve = {
    enable = true;
    # programs.opencode already puts opencode (wrapped with nodejs) on PATH.
    # Installing cfg.package as well would collide on bin/opencode in buildEnv.
    installPackage = false;
    package = lib.mkDefault config.programs.opencode.package;
  };
}
