{ pkgs, src }:
# Reuse the release's own dependency, wheel and CA checks. Its Nix expression
# still hardcodes 0.1.5, including as the hatch-vcs fallback wheel version.
(pkgs.callPackage (src + "/nix/package.nix") { inherit src; }).overrideAttrs (final: prev: {
  inherit src;
  version = "0.14.0";
  env = prev.env // { SETUPTOOLS_SCM_PRETEND_VERSION = final.version; };
})
