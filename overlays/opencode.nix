_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "2.5.1";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-FhnSJyoUMbL+NASmMNkWs1iXmvJN6Qix7fAQSPhJ4wg=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-ydQUJVOesl1VJw75erjqJCdfUz000usIznEB+0EgexQ=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-kjxT81/a1DOHQ+vmiNbTLm4Ug9Qdb5LH0tNZFkRvyG0=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-/sa675IrN84Ob5uLwB+hWnRQkaxMp4DS7d4ZFzBw6kc=";
    };
  };

  release =
    releaseForSystem.${stdenv.hostPlatform.system}
      or (throw "opencode v2 overlay: unsupported system ${stdenv.hostPlatform.system}");
in
{
  opencode = stdenv.mkDerivation {
    pname = "opencode";
    inherit version;

    src = fetchurl {
      url = "https://registry.npmjs.org/@opencode/cli-${release.target}/-/cli-${release.target}-${version}.tgz";
      inherit (release) hash;
    };

    dontStrip = true;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ final.autoPatchelfHook ];
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      final.zlib
      final.openssl
      final.icu
      stdenv.cc.cc.lib
    ];

    installPhase = ''
      runHook preInstall
      install -Dm755 bin/opencode "$out/bin/opencode"
      runHook postInstall
    '';

    meta = {
      description = "OpenCode v2 beta - the open source AI coding agent";
      homepage = "https://opencode.ai";
      license = lib.licenses.mit;
      mainProgram = "opencode";
      platforms = builtins.attrNames releaseForSystem;
    };
  };
}
