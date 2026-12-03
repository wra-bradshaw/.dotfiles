_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "2.4.4";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-GZ9/7fXYZ4TSFDodIxWjjdHx+YQxrKwsr5bgE5H+0lE=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-RC99pR6Bzo5WowBkUuWh3W2c/fAFfglAI7vAyXjATUU=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-euQQ7LYXQ+8V5W7y9XiNWmgeynhK1gl16rsf00YXWeg=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-pU4/2IhiwIcS6IDkdMg/DAo/8MNiCcUejEOM+KYGL3k=";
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
