{ lib
, stdenvNoCC
, nodejs_24
, nodejs-slim_24
, fetchNodeModules
, fetchurl
, makeWrapper
}:
assert lib.assertMsg (lib.versionAtLeast nodejs-slim_24.version "24.22.3")
  "RTL requires Node.js >= 24.22.3. Update nixpkgs or enable nix-bitcoin.useVersionLockedPkgs.";
let self = stdenvNoCC.mkDerivation {
  pname = "rtl";
  version = "0.15.18";

  src = fetchurl {
    url = "https://github.com/Ride-The-Lightning/RTL/archive/refs/tags/v${self.version}.tar.gz";
    hash = "sha256-dHW4NlZvOECM8a7+dghZgw078HsNOmZfW8kf4Fv8LXU=";
  };

  patches = [
    # Synchronize the backup test with completed writes, not a fixed sleep.
    ./wait-for-backup-completion.patch
  ];

  passthru = {
    nodejs = nodejs_24;
    nodejsRuntime = nodejs-slim_24;

    nodeModules = fetchNodeModules {
      inherit (self) src nodejs;
      # TODO-EXTERNAL: Remove `npmFlags` when no longer required
      # See: https://github.com/Ride-The-Lightning/RTL/issues/1182
      npmFlags = "--legacy-peer-deps";
      hash = "sha256-XnAnIMkZyVjukeY64Sc0B9A57Hmu3gLS0DpKecv84n4=";
    };
  };

  nativeBuildInputs = [
    makeWrapper
  ];

  phases = "unpackPhase patchPhase checkPhase installPhase";

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    export HOME=$TMPDIR
    ln -s ${self.nodeModules}/lib/node_modules node_modules
    ${self.nodejs}/bin/node --test test/backend/*.test.mjs
    # Deterministically exercise the CI race: completion takes longer than
    # the old one-second sleep, but all original backup assertions remain.
    ${self.nodejs}/bin/node --import=${../../test/rtl-slow-backup-writes.mjs} \
      --test --test-name-pattern='overlapping refreshes' \
      test/backend/lnd-getinfo-backup.test.mjs
    runHook postCheck
  '';

  # `src` already contains the precompiled frontend and backend.
  # Copy all files required for packaging, like in
  # https://github.com/Ride-The-Lightning/RTL/blob/master/dockerfiles/Dockerfile
  installPhase = ''
    dest=$out/lib/node_modules/rtl
    mkdir -p $dest
    cp -r \
      rtl.js \
      package.json \
      frontend \
      backend \
      ${self.nodeModules}/lib/node_modules \
      $dest

    makeWrapper ${self.nodejsRuntime}/bin/node "$out/bin/rtl" \
      --add-flags "$dest/rtl.js"

    runHook postInstall
  '';

  meta = with lib; {
    description = "A web interface for LND, c-lightning and Eclair";
    homepage = "https://github.com/Ride-The-Lightning/RTL";
    license = licenses.mit;
    maintainers = with maintainers; [ nixbitcoin erikarvstedt ];
    platforms = platforms.unix;
  };
}; in self
