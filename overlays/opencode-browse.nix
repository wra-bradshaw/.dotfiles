_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.5.2";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-C0TgVtQRQ5X6zqNBZonFlooky9jN9ruzTt/4a9wT2kI=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-YgmNxvMUcB20rRZwaXJwRj4kzHZC6Hw09mvicnxkF2Q=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-2liq9gfv9F/CmFIHVviFKfClXm4mH7xy1YYq4E6BjXs=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-BJLaHck8D6UL+nFATExyQwz4C8eMn17iSHk4FJq+tQA=";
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
