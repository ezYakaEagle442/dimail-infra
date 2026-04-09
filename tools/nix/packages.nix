{ pkgs, pkgs-tofu }:
{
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
    (pkgs.python3.withPackages (python-pkgs: [
      python-pkgs.openstacksdk
      python-pkgs.passlib
      python-pkgs.python-ldap
      python-pkgs.boto3
      python-pkgs.configparser
      python-pkgs.libvirt
      python-pkgs.pyhcl
      python-pkgs.pymysql
      python-pkgs.pytest
      python-pkgs.pytest-testinfra
      python-pkgs.molecule
      python-pkgs.molecule-plugins
    ]))
  ];
  opentofu = [
    pkgs-tofu.tflint
    pkgs-tofu.opentofu
  ];
}
