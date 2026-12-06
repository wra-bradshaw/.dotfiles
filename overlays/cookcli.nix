_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.42.0";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x86_64-musl";
      hash = "sha256-iMHdoRmWQidCVCQUMokSSgzOXlqg0bwgrUZZYGabg74=";
    };
    "aarch64-linux" = {
      target = "linux-aarch64-musl";
      hash = "sha256-CYoTpVijxRCiHKVKVkEcMnYvtBuFtzEFKYCmA76BiXo=";
    };
    "x86_64-darwin" = {
      target = "macos-x86_64";
      hash = "sha256-0lBhC7aJOR0U989R/WqA0nEx4YFM4Se8JSY1X7Y8VHE=";
    };
    "aarch64-darwin" = {
      target = "macos-aarch64";
      hash = "sha256-G4tmAq5Pt+HjygBmDmKAX7ikdq2m3B2MCprqBtaJlhI=";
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
