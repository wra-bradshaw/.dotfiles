_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.85.0";

  releaseForSystem = {
    "x86_64-linux" = {
      asset = "cua-driver-rs-${version}-linux-x86_64-binary.tar.gz";
      hash = "sha256-f9J5drI/WYbpRxpFNraK+lLM4SDrbrF55b/THlUm4aw=";
    };
    "aarch64-linux" = {
      asset = "cua-driver-rs-${version}-linux-arm64-binary.tar.gz";
      hash = "sha256-zh913N7+3XULLkptORrmcrMt2YJ9NgYhQO0FhBAZ9gk=";
    };
    "x86_64-darwin" = {
      asset = "cua-driver-rs-${version}-darwin-universal.tar.gz";
      hash = "sha256-fyYrflwU/3jrxw+MMsZboLIgJVtcSt5KHKGO/GGycgc=";
    };
    "aarch64-darwin" = {
      asset = "cua-driver-rs-${version}-darwin-universal.tar.gz";
      hash = "sha256-fyYrflwU/3jrxw+MMsZboLIgJVtcSt5KHKGO/GGycgc=";
    };
  };

  release =
    releaseForSystem.${stdenv.hostPlatform.system}
      or (throw "cua-driver overlay: unsupported system ${stdenv.hostPlatform.system}");
in
{
  cua-driver = stdenv.mkDerivation {
    pname = "cua-driver";
    inherit version;

    src = fetchurl {
      url = "https://github.com/trycua/cua/releases/download/cua-driver-rs-v${version}/${release.asset}";
      inherit (release) hash;
    };

    sourceRoot =
      if stdenv.hostPlatform.isDarwin then "cua-driver-rs-${version}-darwin-universal" else ".";

    dontBuild = true;
    dontStrip = true;
    # Preserve the Developer ID code signature on CuaDriver.app on macOS.
    dontFixup = stdenv.hostPlatform.isDarwin;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ final.autoPatchelfHook ];
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      stdenv.cc.cc.lib
      final.libxkbcommon
      final.libx11
      final.libxi
      final.libXtst
    ];

    installPhase =
      if stdenv.hostPlatform.isDarwin then
        ''
          runHook preInstall
          # Keep the signed app bundle under libexec so Home Manager's copyApps
          # does not create a duplicate alongside /Applications/CuaDriver.app.
          mkdir -p "$out/libexec" "$out/bin"
          cp -R "CuaDriver.app" "$out/libexec/"

          cat > "$out/bin/cua-driver" <<EOF
          #!/bin/sh
          if [ -x "/Applications/CuaDriver.app/Contents/MacOS/cua-driver" ]; then
            exec "/Applications/CuaDriver.app/Contents/MacOS/cua-driver" "\$@"
          fi
          exec "$out/libexec/CuaDriver.app/Contents/MacOS/cua-driver" "\$@"
          EOF
          chmod 755 "$out/bin/cua-driver"
          runHook postInstall
        ''
      else
        ''
          runHook preInstall
          install -Dm755 cua-driver "$out/bin/cua-driver"
          install -Dm755 cua-cursor-theme "$out/bin/cua-cursor-theme"
          if [ -d wayland-helper ]; then
            mkdir -p "$out/share/cua-driver"
            cp -R wayland-helper "$out/share/cua-driver/"
          fi
          runHook postInstall
        '';

    meta = {
      description = "Background computer-use driver and MCP server for macOS and Linux";
      homepage = "https://github.com/trycua/cua";
      license = lib.licenses.mit;
      mainProgram = "cua-driver";
      platforms = builtins.attrNames releaseForSystem;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  };
}
