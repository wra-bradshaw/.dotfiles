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
        cook-mcp
        cua-driver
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
      plugin = [ "@anthonyhaussman/opencode-agy-auth" ];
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
        cook = {
          type = "local";
          command = [
            "${pkgs.cook-mcp}/bin/cook-mcp"
          ];
          enabled = true;
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
          environment = {
            COOK_RECIPES_DIR = "${config.home.homeDirectory}/Library/Mobile Documents/com~apple~CloudDocs/Recipes";
          };
        };
        cua-driver = {
          type = "local";
          command = [
            "${pkgs.cua-driver}/bin/cua-driver"
            "mcp"
          ];
          enabled = true;
        };
        notion = {
          type = "remote";
          url = "https://mcp.notion.com/mcp";
          enabled = true;
        };
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        discord = {
          type = "remote";
          url = "http://127.0.0.1:7326/mcp";
          enabled = true;
        };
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

  services.opencode-serve = {
    enable = true;
    # programs.opencode already puts opencode (wrapped with nodejs) on PATH.
    # Installing cfg.package as well would collide on bin/opencode in buildEnv.
    installPackage = false;
    package = lib.mkDefault config.programs.opencode.package;
  };
}
