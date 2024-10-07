{
  description = "dimail-infra tooling";

  inputs = {
    nixpkgs-2405.url = "https://nixos.org/channels/nixos-24.05/nixexprs.tar.xz";
    nixpkgs-terraform.url = "https://github.com/NixOS/nixpkgs/archive/4ab8a3de296914f3b631121e9ce3884f1d34e1e5.tar.gz";
  };

  outputs = { self, nixpkgs, nixpkgs-2405, nixpkgs-terraform }:
  let
    pkgs = import nixpkgs { system = "x86_64-linux"; config.allowUnfree = true; };
    pkgs-terraform = import nixpkgs-terraform {system = "x86_64-linux"; };
    pkgs-2405 = import nixpkgs-2405 {system = "x86_64-linux"; };
  in {
    devShell.x86_64-linux = pkgs.mkShell {
      nativeBuildInputs = with pkgs-2405.buildPackages; [
        git git-lfs
        pkgs.jetbrains.idea-ultimate
        pkgs.jetbrains.pycharm-professional
        tflint
        pkgs-terraform.terraform
        pkgs.nodejs
        pkgs.nushell
        ansible
        ansible-lint
        (pkgs-2405.python3.withPackages (python-pkgs: [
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
        export PS1="\n\[\033[1;32m\][\[\e]0;\u@\h: \w\a\]\u@\033[1;34m\]dimail-infra\033[1;32m]:\w]\$\[\033[0m\] "
      '';
    };
  };
}
