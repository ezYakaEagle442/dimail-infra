{
  description = "dimail-infra tooling";

  inputs = {
    nixpkgs-2411.url = "https://nixos.org/channels/nixos-24.11/nixexprs.tar.xz";
  };

  outputs = { self, nixpkgs-2411 }:
  let
    pkgs = import nixpkgs-2411 { system = "x86_64-linux"; config.allowUnfree = true; };
    dev = ( import ./dev.nix { inherit pkgs; });
    ansible = ( import ./ansible.nix { inherit pkgs; });
    opentofu = ( import ./opentofu.nix { inherit pkgs; });
  in {
    devShell.x86_64-linux = pkgs.mkShell {
      nativeBuildInputs = dev ++ ansible ++ opentofu;
      shellHook = ''
        export ANSIBLE_DISPLAY_OK_HOSTS=yes
        export PS1="\n\[\033[1;36m\][\[\e]0;\u@\h: \w\a\]\u@\h:\w]\$\[\033[0m\] "
      '';
    };
    ansible = pkgs.mkShell { nativeBuildInputs = ansible; };
  };
}
