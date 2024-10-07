{ pkgs ? import <nixpkgs> {} }:
let
    # terraform 1.5.7
    terraformPkgs = import (
      fetchTarball https://github.com/NixOS/nixpkgs/archive/4ab8a3de296914f3b631121e9ce3884f1d34e1e5.tar.gz
    ) { };
    myTerraform = terraformPkgs.terraform;
    
    stable = import (fetchTarball https://nixos.org/channels/nixos-24.05/nixexprs.tar.xz) { };
    # last available intelliJ
    # ideaPkgs = import (fetchTarball https://nixos.org/channels/nixos-unstable/nixexprs.tar.xz) { };
    # myIdea = ideaPkgs.jetbrains.idea-ultimate;
    # myPycharm = ideaPkgs.jetbrains.pycharm-professional;
in
  pkgs.mkShell {
    nativeBuildInputs = with stable.buildPackages; [
      git git-lfs
      # myIdea 
      # myPycharm
      tflint
      myTerraform
      nodejs
      nushell
      ansible
      ansible-lint
      (stable.python3.withPackages (python-pkgs: [
        python-pkgs.openstacksdk
        python-pkgs.passlib
        python-pkgs.python-ldap
        python-pkgs.boto3
        python-pkgs.configparser
        python-pkgs.pyhcl
        python-pkgs.pytest
      ]))
    ];
    shellHook = ''
      export ANSIBLE_DISPLAY_OK_HOSTS=yes
    '';
  }
