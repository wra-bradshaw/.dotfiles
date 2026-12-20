_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.43.1";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x86_64-musl";
      hash = "sha256-1iJFlXj+e44ZKyyRYfN1W+dBatqWyET54wjMhRDZ1rU=";
    };
    "aarch64-linux" = {
      target = "linux-aarch64-musl";
      hash = "sha256-8Yy76uTJbqPAwqm1FbMN1J4dPnaOkFi/PoAnHKRoES0=";
    };
    "x86_64-darwin" = {
      target = "macos-x86_64";
      hash = "sha256-N9MhwA2t+24ue7lFF7rhHN4Ta6NluuGDGKLY/Nfuo5g=";
    };
    "aarch64-darwin" = {
      target = "macos-aarch64";
      hash = "sha256-zSVv6em7UiziJYd3Vfq3Dw/ydM2RZOOGr6LtRk3V1Wc=";
    };
  };

  release =
    releaseForSystem.${stdenv.hostPlatform.system}
      or (throw "cookcli overlay: unsupported system ${stdenv.hostPlatform.system}");
in
{
  cookcli = stdenv.mkDerivation {
    pname = "cookcli";
    inherit version;

    src = fetchurl {
      url = "https://github.com/cooklang/cookcli/releases/download/v${version}/cook-${version}-${release.target}.tar.gz";
      inherit (release) hash;
    };

    sourceRoot = ".";

    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 cook "$out/bin/cook"
      runHook postInstall
    '';

    meta = {
      description = "Command line tools for working with Cooklang recipes";
      homepage = "https://cooklang.org/cli/";
      license = lib.licenses.mit;
      mainProgram = "cook";
      platforms = builtins.attrNames releaseForSystem;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  };
}
