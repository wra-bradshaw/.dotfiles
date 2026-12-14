_:
(
  _final: prev:
  let
    inherit (prev) lib;

    version = "0.14.1";
    commit = "daa6e80";
    date = "2026-12-13T06:34:56Z";
  in
  {
    ical = prev.buildGoModule (finalAttrs: {
      pname = "ical";
      inherit version;

      src = prev.fetchFromGitHub {
        owner = "BRO3886";
        repo = "ical";
        tag = "v${finalAttrs.version}";
        hash = "sha256-tpNLgiwGAgdrgOrgaTkRKa/BIG3T5K+O9w2iSFJ91Cg=";
      };

      vendorHash = "sha256-5fN91bEExMp3q9TeWU8gXMTM2zFz2eHs64Mzk3ku5fQ=";

      ldflags = [
        "-X main.version=v${version}"
        "-X main.commit=${commit}"
        "-X main.date=${date}"
      ];

      meta = {
        description = "Fast native macOS Calendar CLI built on EventKit";
        homepage = "https://ical.sidv.dev";
        license = lib.licenses.mit;
        mainProgram = "ical";
        platforms = lib.platforms.darwin;
      };
    });
  }
)
