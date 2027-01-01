{
  config,
  pkgs,
  lib,
  ...
}:
{
  programs.antigravity-cli = {
    enable = true;

    # agy rewrites settings.json (model choice, trusted workspaces) and
    # mcp_config.json itself, so merge declared values into writable files
    # instead of replacing them with immutable store symlinks. Declared
    # values win; agy's own additions survive.
    mutableSettings = true;

    settings = {
      "$schema" = "https://antigravity.google/schemas/v1/settings.json";

      # Auto mode: auto-approve workspace edits and evaluate commands
      # (running them in the terminal sandbox by default).
      agentMode = "auto";

      # opencode: cli.theme.name = "system"
      colorScheme = "adaptive";

      # opencode: cli.session.thinking = "hide"
      showThinking = false;

      # opencode: cli.animations = true
      runningLightSpeed = "medium";

      # Full-screen TUI in the alternate screen buffer, not inline.
      # /config: Rendering Mode.
      altScreenMode = "always";
    };

    # Same global context as opencode's AGENTS.md.
    # (opencode's cli.diffs.wrap, session.sidebar/scrollbar, and tabs.mode
    # have no agy equivalents, and ~/.agents/skills is already discovered
    # by agy, so neither needs copying.)
    context.AGENTS = config.programs.opencode.context;

    mcpServers = {
      browse = {
        command = "${pkgs.opencode-browse}/bin/browse";
        args = [ "mcp" ];
        env.OPENCODE_BROWSER_AUTO_UPDATE = "off";
      };
      cook = {
        command = "${pkgs.cook-mcp}/bin/cook-mcp";
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
        env.COOK_RECIPES_DIR = "${config.home.homeDirectory}/Library/Mobile Documents/com~apple~CloudDocs/Recipes";
      };
      cua-driver = {
        command = "${pkgs.cua-driver}/bin/cua-driver";
        args = [ "mcp" ];
      };
      notion = {
        url = "https://mcp.notion.com/mcp";
      };
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      discord = {
        url = "http://127.0.0.1:7326/mcp";
      };
      karagoz = {
        command = "${pkgs.karagoz-mcp}/bin/karagoz";
        args = [ "mcp" ];
      };
    };
  };
}
