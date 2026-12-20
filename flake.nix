{
  description = "Will's macOS and NixOS systems";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/1e69be93f90631933f1b6cb823bc985c152d2575";
    # TODO: Remove workaround: git-credential-manager isn't cached for aarch64-linux at the main nixpkgs revision (https://hydra.nixos.org/job/nixpkgs/unstable/git-credential-manager.aarch64-linux); drop this input and overlays/git-credential-manager.nix together once select-nixpkgs.py reports it cached there
    nixpkgs-git-credential-manager.url = "github:NixOS/nixpkgs/082643466abda56ec087bdb1279e1e1777d9c5ca";

    flake-parts.url = "https://flakehub.com/f/hercules-ci/flake-parts/0.1.*";
    nixos-unified = {
      url = "github:srid/nixos-unified";
    };

    nix-darwin = {
      url = "https://flakehub.com/f/nix-darwin/nix-darwin/0.1.*";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "https://flakehub.com/f/nix-community/home-manager/0.1.*";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    nix-colors.url = "github:misterio77/nix-colors";

    brew-nix = {
      url = "github:BatteredBunny/brew-nix";
      inputs.brew-api.follows = "brew-api";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    brew-api = {
      url = "github:BatteredBunny/brew-api";
      flake = false;
    };
    paneru = {
      url = "github:karinushka/paneru";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    neru = {
      url = "https://flakehub.com/f/y3owk1n/neru/0.1.*";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    snap = {
      url = "github:wra-bradshaw/snap";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    cf-nix-cache = {
      url = "github:wra-bradshaw/cf-nix-cache";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dilly-dally = {
      url = "github:wra-bradshaw/dilly-dally";
      flake = false;
    };
    toggle-overlay-app = {
      url = "github:wra-bradshaw/toggle-overlay-app";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ ./modules/flake/toplevel.nix ];
    };
}
