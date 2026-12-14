{ pkgs, src }:
# Reuse the release's own dependency, wheel and CA checks. Its Nix expression
# still hardcodes 0.1.5, including as the hatch-vcs fallback wheel version.
(pkgs.callPackage (src + "/nix/package.nix") {
  inherit src;
  python3 = pkgs.python3 // {
    pkgs = pkgs.python3.pkgs // { fastapi = pkgs.callPackage ./fastapi.nix {}; };
  };
}).overrideAttrs (final: prev: {
  inherit src;
  preCheck = (prev.preCheck or "") + ''
    python -c 'import fastapi; from packaging.version import Version; assert Version(fastapi.__version__) >= Version("0.163.2")'
  '';
  version = "0.14.0";
  env = prev.env // { SETUPTOOLS_SCM_PRETEND_VERSION = final.version; };
})
