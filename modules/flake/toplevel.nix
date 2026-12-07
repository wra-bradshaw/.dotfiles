{
  config,
  inputs,
  lib,
  ...
}:
{
  imports = [ inputs.nixos-unified.flakeModules.default ];

  systems = lib.mkForce [
    "aarch64-darwin"
    "aarch64-linux"
  ];

  flake = {
    darwinConfigurations.willmb = config.flake.nixos-unified.lib.mkMacosSystem {
      home-manager = true;
    } ../../configurations/darwin/willmb.nix;
    nixosConfigurations.willnixos = config.flake.nixos-unified.lib.mkLinuxSystem {
      home-manager = true;
    } ../../configurations/nixos/willnixos.nix;

    darwinModules = {
      app-overlays = ../darwin/app-overlays.nix;
      helium-web-apps = ../darwin/helium-web-apps.nix;
      solar-wallpaper = ../darwin/solar-wallpaper.nix;
      system = ../darwin/system.nix;
    };
    nixosModules = {
      niri-workstation = ../nixos/niri-workstation.nix;
      system = ../nixos/system.nix;
    };
    overlays = {
      active = import ../../overlays/active.nix { inherit inputs; };
      annas-mcp = import ../../overlays/annas-mcp.nix { };
      apfel-llm = import ../../overlays/apfel-llm.nix { };
      cook-mcp = import ../../overlays/cook-mcp.nix { };
      cookcli = import ../../overlays/cookcli.nix { };
      cua-driver = import ../../overlays/cua-driver.nix { };
      foqos = import ../../overlays/foqos.nix { };
      git-credential-manager = import ../../overlays/git-credential-manager.nix { };
      harlequin = import ../../overlays/harlequin.nix { inherit inputs; };
      helium = import ../../overlays/helium.nix { };
      hex = import ../../overlays/hex.nix { };
      ical = import ../../overlays/ical.nix { };
      karagoz-mcp = import ../../overlays/karagoz-mcp.nix { };
      lookaway = import ../../overlays/lookaway.nix { };
      opencode = import ../../overlays/opencode.nix { };
      opencode-browse = import ../../overlays/opencode-browse.nix { };
      rex-app = import ../../overlays/rex-app.nix { };
      vtsls = import ../../overlays/vtsls.nix { inherit inputs; };
    };
  };

  perSystem =
    {
      pkgs,
      self',
      ...
    }:
    {
      formatter = pkgs.nixfmt-tree;
      devShells.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          deadnix
          nixd
          nixfmt
          statix
        ];
      };
      packages.default = self'.packages.activate;
    };
}
