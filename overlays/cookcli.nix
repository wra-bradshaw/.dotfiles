_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.45.0";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x86_64-musl";
      hash = "sha256-zUk51jPDY3NyF906HjuR/nnMF1p/U3ZcZcKhFE9MC+8=";
    };
    "aarch64-linux" = {
      target = "linux-aarch64-musl";
      hash = "sha256-+M2HVgnKF4VXgrg85Pqi8xecG9mmK9V650JTckaqXEM=";
    };
    "x86_64-darwin" = {
      target = "macos-x86_64";
      hash = "sha256-ur3HnyZcCTrKF9RCt6a6xW6eYPY1UNI8QIvg30esZCE=";
    };
    "aarch64-darwin" = {
      target = "macos-aarch64";
      hash = "sha256-xVXu+JCTJ/l6+pQ6g78MrjvQTRIcm5+dFjfrRHfkN30=";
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
