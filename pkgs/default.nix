let
  nixpkgsPinned = import ./nixpkgs-pinned.nix;
in
# Set default values for use without flakes
{ pkgs ? import <nixpkgs> { config = {}; overlays = []; }
, pkgsUnstable ? import nixpkgsPinned.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config = {};
    overlays = [];
  }
, cdk ? null
, lnurl-mint ? null
}:
let
  # Temporary, scoped servicing until our pinned channels carry these releases.
  # Generated with nixpkgs' dotnet/binary/update.sh -o FILE 10.0.16.
  servicedDotnet = p: if p.lib.versionAtLeast p.dotnetCorePackages.aspnetcore_10_0.version "10.0.16"
    then p.dotnetCorePackages else p.dotnetCorePackages.buildDotnetSdk ./dotnet-10.0.16.nix;
  # Source and hash from nixpkgs PR #599489; keep its Go patches/build flags.
  servicedGo = pkgsUnstable.go_1_27.overrideAttrs (final: _: {
    version = "1.27.5";
    src = pkgsUnstable.fetchurl {
      url = "https://go.dev/dl/go${final.version}.src.tar.gz";
      hash = "sha256-cri6xmlmaxpycG8HA7q/iTbzFhg6/UzcR5rbKlmzR3k=";
    };
  });
  self = {
  # Expose the same Core derivation through packages.<system> and the module.
  inherit (self.pinned) bitcoind;
  inherit (pkgsUnstable) clightning fulcrum;
  btcpayserver = pkgsUnstable.btcpayserver.override { dotnetCorePackages = servicedDotnet pkgsUnstable; };
  lnd = if pkgs.lib.versionAtLeast pkgsUnstable.lnd.go.version "1.27.5" then pkgsUnstable.lnd else
    pkgsUnstable.lnd.override { buildGoModule = pkgsUnstable.buildGoModule.override { go = servicedGo; }; };
  clightning-rest = pkgs.callPackage ./clightning-rest { inherit (self) fetchNodeModules; };
  clightning-plugins = pkgs.lib.recurseIntoAttrs (import ./clightning-plugins pkgs self.nbPython3Packages);
  clnrest = pkgs.callPackage ./clnrest { inherit (self.pinned) clightning; };
  joinmarket = pkgs.callPackage ./joinmarket { inherit (self) nbPython3PackagesJoinmarket; };
  lndinit = pkgs.callPackage ./lndinit { };
  liquid-swap = pkgs.python3Packages.callPackage ./liquid-swap { };
  nbxplorer = pkgs.callPackage ./nbxplorer { dotnetCorePackages = servicedDotnet pkgs; };
  rtl = pkgs.callPackage ./rtl { inherit (self) fetchNodeModules; };
  inherit (pkgs.callPackage ./mempool { inherit (self) fetchNodeModules; })
    mempool-backend
    mempool-frontend
    mempool-rust-gbt
    mempool-nginx-conf;
  trustedcoin = pkgs.callPackage ./trustedcoin { };

  cdk-mintd-static = pkgs.callPackage ./cdk-mintd-static { inherit cdk; };
  cdk-cli-static = pkgs.callPackage ./cdk-cli-static { inherit cdk; };

  lnurl-mint = pkgs.callPackage ./lnurl-mint { src = lnurl-mint; };

  inherit (self.pyPkgs.nbPython3PackagesWithUnlockedEcdsa) hwi;

  pyPkgs = import ./python-packages self pkgs.python3;
  inherit (self.pyPkgs)
    nbPython3Packages
    nbPython3PackagesJoinmarket;

  fetchNodeModules = pkgs.callPackage ./build-support/fetch-node-modules.nix { };

  # Internal pkgs
  krops = import ./krops { inherit pkgs; };

  # Deprecated pkgs
  generate-secrets = import ./generate-secrets-deprecated.nix;
  nixops19_09 = pkgs.callPackage ./nixops { };

  pinned = import ./pinned.nix pkgs pkgsUnstable // {
    inherit (self) btcpayserver lnd nbxplorer;
  };

  modulesPkgs = self // self.pinned;
}; in self
