# Scoped to LNURLmint until its nixpkgs Python set contains the fix for
# GHSA-f56c-v883-vx8r. Use the same interpreter as the rest of the mint.
{ lib, fetchPypi, python3Packages }:
let
  ps = python3Packages;
  wheel = { pname, version, sha256, dependencies, imports }:
    ps.buildPythonPackage {
      inherit pname version dependencies;
      format = "wheel";
      src = fetchPypi {
        inherit pname version sha256;
        format = "wheel";
        python = "py3";
        dist = "py3";
      };
      pythonImportsCheck = imports;
    };
  otel = if lib.versionAtLeast ps.opentelemetry-api.version "1.44.0"
    then ps.opentelemetry-api else wheel {
      pname = "opentelemetry_api";
      version = "1.44.0";
      sha256 = "94b98c893a91b88657eaac1e3ba89618cdb85be6918196705354f34728b2cdef";
      dependencies = [ ps.typing-extensions ];
      imports = [ "opentelemetry.trace" ];
    };
in if lib.versionAtLeast ps.fastapi.version "0.163.2" then ps.fastapi else wheel {
  pname = "fastapi";
  version = "0.163.2";
  sha256 = "825a8fdd18d7bfcb1b86735e9805c59b7400d55c4060d3df5331b62ae452f004";
  dependencies = with ps; [ starlette anyio pydantic typing-extensions typing-inspection annotated-doc otel ];
  imports = [ "fastapi" ];
}
