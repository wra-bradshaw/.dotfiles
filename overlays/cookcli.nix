_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.43.0";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x86_64-musl";
      hash = "sha256-MhLLYflqM0OYxAGBRgdYb5qjTQUoz8Xrndc/ZadXqwM=";
    };
    "aarch64-linux" = {
      target = "linux-aarch64-musl";
      hash = "sha256-OaA2iZQih3mbK1Ul/voAIz88Ph0TIHZwdMGWcqUsBYk=";
    };
    "x86_64-darwin" = {
      target = "macos-x86_64";
      hash = "sha256-E3OQp/3VAMPVsBgaymL/G9GSoL6XlJPp7AYG4+BWPAI=";
    };
    "aarch64-darwin" = {
      target = "macos-aarch64";
      hash = "sha256-kfqQpGzF9Elhpe6gHOFcWVJenvNeY6V5p2IQ7dPKoqA=";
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
