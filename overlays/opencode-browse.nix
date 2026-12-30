_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.5.4";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-g/oe8bskODYjNQn2I2iwDDe7z2LpNzDVWsrraEjVuX0=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-kiqnWGto+WyT0pLMZRQy+cPxRaP36cBTJocFCEwnQxY=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-T7vwfYgQPo2uUIH2A5phyDDJbpps+h56x/d+VK53kwI=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-KfH3RVGnTmPNl91CBfIRDONsnto9cDcXgpvOZwJ+bzA=";
    };
  };

  release =
    releaseForSystem.${stdenv.hostPlatform.system}
      or (throw "opencode-browse overlay: unsupported system ${stdenv.hostPlatform.system}");
in
{
  opencode-browse = stdenv.mkDerivation {
    pname = "opencode-browse";
    inherit version;

    src = fetchurl {
      url = "https://registry.npmjs.org/@opencode/browse-${release.target}/-/browse-${release.target}-${version}.tgz";
      inherit (release) hash;
    };

    dontBuild = true;
    dontStrip = true;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ final.autoPatchelfHook ];

    installPhase = ''
      runHook preInstall
      install -Dm755 bin/browse "$out/bin/browse"
      runHook postInstall
    '';

    meta = {
      description = "Let your AI agents use your real browser: an MCP server and a Chromium extension";
      homepage = "https://github.com/anomalyco/browse";
      license = lib.licenses.mit;
      mainProgram = "browse";
      platforms = builtins.attrNames releaseForSystem;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  };
}
