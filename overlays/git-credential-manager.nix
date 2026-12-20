{ inputs }:
(_final: prev: {
  # TODO: Remove workaround: uses the nixpkgs-git-credential-manager input in flake.nix; remove both together
  git-credential-manager =
    if builtins.elem prev.stdenv.hostPlatform.system [ "aarch64-linux" ] then
      inputs.nixpkgs-git-credential-manager.legacyPackages.${prev.stdenv.hostPlatform.system}.git-credential-manager
    else
      prev.git-credential-manager;
})
