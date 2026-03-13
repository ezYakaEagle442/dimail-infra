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
      python-pkgs.pyhcl
      python-pkgs.pytest
    ]))
  ];
  opentofu = [
    pkgs-tofu.tflint
    pkgs-tofu.opentofu
  ];
}
