let
  fetchNixpkgs = { rev, sha256 }:
    builtins.fetchTarball {
      url = "https://github.com/nixos/nixpkgs/archive/${rev}.tar.gz";
      inherit sha256;
    };

  fetch = input: let
    inherit (input) locked;
  in fetchNixpkgs {
    inherit (locked) rev;
    sha256 = locked.narHash;
  };

  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  # Node names need not match input names (CDK also has nixpkgs inputs).
  rootInputs = lock.nodes.${lock.root}.inputs;
  lockedInputs = builtins.mapAttrs (_: node: lock.nodes.${node}) rootInputs;
in
{
  nixpkgs = fetch lockedInputs.nixpkgs;
  nixpkgs-unstable = fetch lockedInputs.nixpkgs-unstable;
}
