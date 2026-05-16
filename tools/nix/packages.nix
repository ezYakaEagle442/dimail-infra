{ pkgs, pkgs-tofu }:
let
  python-novaclient = pkgs.python313.pkgs.buildPythonPackage rec {
    pname = "python_novaclient";
    version = "18.13.0";
    pyproject = true;
    src = pkgs.fetchPypi {
      inherit pname version;
      hash = "sha256-gSJy+jb64ELFwZWq7q8OXfLKd+3LnJ4f1mlD850yvEs="; # À remplir avec `nix-prefetch-url`
    };
    propagatedBuildInputs = with pkgs.python313Packages; [
      setuptools
      pbr
      prettytable
      keystoneauth1
      oslo-i18n
      oslo-serialization
      oslo-utils
      iso8601
    ];
  };

in {
  dev = [
    pkgs.cdrkit
    pkgs.git 
    pkgs.git-lfs
    pkgs.nodejs
    pkgs.nushell
    pkgs.envsubst
    pkgs.osc-cli
    pkgs.oath-toolkit
    pkgs.libxslt
    pkgs.yamllint
  ];
  ansible = [
    pkgs.ansible
    pkgs.ansible-lint
    pkgs.openssh
    (pkgs.python3.withPackages (python-pkgs: [
      python-pkgs.boto3
      python-pkgs.configparser
      python-pkgs.libvirt
      python-pkgs.molecule
      python-pkgs.molecule-plugins
      python-novaclient
      python-pkgs.openstacksdk
      python-pkgs.passlib
      python-pkgs.pydantic
      python-pkgs.pyhcl
      python-pkgs.pymysql
      python-pkgs.pytest
      python-pkgs.pytest-testinfra
      python-pkgs.python-ldap
    ]))
  ];
  opentofu = [
    pkgs-tofu.tflint
    pkgs-tofu.opentofu
  ];
}
