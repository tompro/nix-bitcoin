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
  inherit (pkgsUnstable) fulcrum;
  clightning = pkgsUnstable.clightning.overrideAttrs (final: _: {
    version = "26.06.12";
    src = pkgsUnstable.fetchurl {
      url = "https://github.com/ElementsProject/lightning/releases/download/v${final.version}/clightning-v${final.version}.zip";
      hash = "sha256-e4XJ8WT0X386mEmj9dIbZMq5HbunpR95Lcyq2REiJK0=";
    };
  });
  btcpayserver = pkgsUnstable.btcpayserver.override {
    dotnetCorePackages = servicedDotnet pkgsUnstable;
    # Set nugetDeps before buildDotnetModule constructs the offline feed.
    buildDotnetModule = args: pkgsUnstable.buildDotnetModule (args // rec {
      version = "2.5.1";
      src = pkgsUnstable.fetchFromGitHub {
        owner = "btcpayserver";
        repo = "btcpayserver";
        tag = "v${version}";
        hash = "sha256-0eARDp5idfZewDJf1MlZPSptF/p/XSxhAF8GhvQc1yo=";
      };
      nugetDeps = ./btcpayserver/deps.json;
      meta = args.meta // { changelog = "https://github.com/btcpayserver/btcpayserver/blob/v${version}/Changelog.md"; };
    });
  };
  lnd = (if pkgs.lib.versionAtLeast pkgsUnstable.lnd.go.version "1.27.5" then pkgsUnstable.lnd else
    pkgsUnstable.lnd.override { buildGoModule = pkgsUnstable.buildGoModule.override { go = servicedGo; }; }
  ).overrideAttrs (final: _: {
    version = "0.22.0-beta";
    src = pkgsUnstable.fetchFromGitHub {
      owner = "lightningnetwork";
      repo = "lnd";
      tag = "v${final.version}";
      hash = "sha256-I3NXlnjxgozpyczg9eQq8YtwujL0eNlQ9KPBdKs3DxI=";
    };
    vendorHash = "sha256-Mo4zI5q0yzo0GxTxUCDUqivDZ0YWTB0Y7IpjuoQ+Urc=";
  });
  clightning-rest = pkgs.callPackage ./clightning-rest { inherit (self) fetchNodeModules; };
  clightning-plugins = pkgs.lib.recurseIntoAttrs (import ./clightning-plugins pkgs self.nbPython3Packages);
  clnrest = pkgs.callPackage ./clnrest { inherit (self.pinned) clightning; };
  joinmarket = pkgs.callPackage ./joinmarket { inherit (self) nbPython3PackagesJoinmarket; };
  lndinit = pkgs.callPackage ./lndinit { };
  liquid-swap = pkgs.python3Packages.callPackage ./liquid-swap { };
  nbxplorer = pkgs.callPackage ./nbxplorer { dotnetCorePackages = servicedDotnet pkgs; };
  rtl = pkgs.callPackage ./rtl rec {
    inherit (self) fetchNodeModules;
    # Backport nixpkgs #599757 for RTL only, including its build-time npm.
    nodejs-slim_24 = if pkgs.lib.versionAtLeast pkgs.nodejs-slim_24.version "24.24.0"
      then pkgs.nodejs-slim_24 else pkgs.nodejs-slim_24.overrideAttrs (final: _: {
        version = "24.24.0";
        src = pkgs.fetchurl {
          url = "https://nodejs.org/dist/v${final.version}/node-v${final.version}.tar.xz";
          sha256 = "8ee4652b61182ed3770d20d2d2e3ac9cdab571328ebd3f0289359ae2392fbbdd";
        };
      });
    nodejs_24 = pkgs.nodejs_24.override { nodejs-slim = nodejs-slim_24; };
  };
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
    inherit (self) btcpayserver clightning lnd nbxplorer;
  };

  modulesPkgs = self // self.pinned;
}; in self
