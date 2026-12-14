# Run: nix eval --impure --json --file test/security-packages.nix
let
  flake = builtins.getFlake (toString ./..);
  inherit (flake.inputs.nixpkgs) lib;
  checkSystem = system:
    let
      packages = flake.lib.mkNbPkgs { inherit system; };
      config = (lib.nixosSystem {
        inherit system;
        modules = [ flake.nixosModules.default { system.stateVersion = "26.05"; } ];
      }).config;
    in
      assert packages.bitcoind == config.services.bitcoind.package;
      assert flake.packages.${system}.bitcoind == packages.bitcoind;
      assert lib.versionAtLeast packages.bitcoind.version "32.1";
      assert lib.all (pkg: lib.versionAtLeast pkg.dotnet-runtime.version "10.0.16")
        [ packages.nbxplorer packages.btcpayserver ];
      assert lib.all (pkg: lib.any (p: lib.versionAtLeast (p.version or "0") "10.0.405"
        && lib.hasPrefix "dotnet-sdk" (p.pname or "")) pkg.nativeBuildInputs)
        [ packages.nbxplorer packages.btcpayserver ];
      assert lib.versionAtLeast packages.btcpayserver.version "2.5.0";
      assert lib.any (dep: dep.pname or "" == "fastapi" && lib.versionAtLeast dep.version "0.163.2")
        packages.lnurl-mint.dependencies;
      assert packages.pinned.btcpayserver == packages.btcpayserver;
      assert config.nix-bitcoin.pkgs.btcpayserver == packages.btcpayserver;
      assert lib.versionAtLeast packages.clightning.version "26.06.10";
      assert packages.pinned.clightning == packages.clightning;
      assert config.services.clightning.package == packages.clightning;
      assert packages.clnrest.src == packages.clightning.src;
      assert lib.versionAtLeast packages.fulcrum.version "2.1.4";
      assert config.services.lnd.package == packages.lnd;
      assert lib.versionAtLeast packages.lnd.go.version "1.27.5";
      assert lib.versionAtLeast packages.nbxplorer.version "2.6.24";
      assert lib.versionAtLeast packages.rtl.version "0.15.18";
      assert lib.versionAtLeast packages.mempool-backend.nodejsRuntime.version "26.15.0";
      assert lib.versionAtLeast flake.inputs.cdk.packages.${system}.cdk-mintd-static.version "0.18.8";
      true;
in { packages = assert lib.all checkSystem flake.lib.supportedSystems; true; }
