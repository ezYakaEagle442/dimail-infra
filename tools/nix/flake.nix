{
  description = "dimail-infra tooling";

  inputs = {
    nixpkgs-2411.url = "https://nixos.org/channels/nixos-unstable/nixexprs.tar.xz";
    nixpkgs-tofu-19.url = "https://github.com/NixOS/nixpkgs/archive/21808d22b1cda1898b71cf1a1beb524a97add2c4.tar.gz";
  };

  outputs = { self, nixpkgs-2411, nixpkgs-tofu-19 }:
  let
    pkgs = import nixpkgs-2411 { system = "x86_64-linux"; };
    pkgs-tofu = import nixpkgs-tofu-19 {  system = "x86_64-linux"; };
    packages = (import ./packages.nix { inherit pkgs; inherit pkgs-tofu; });
#    dev = ( import ./dev.nix { inherit pkgs; });
#    ansible = ( import ./ansible.nix { inherit pkgs; });
#    opentofu = ( import ./opentofu.nix { inherit pkgs-tofu; });
  in {
    devShell.x86_64-linux = pkgs.mkShell {
      nativeBuildInputs = packages.dev ++ packages.ansible ++ packages.opentofu;
      shellHook = ''
        export ANSIBLE_DISPLAY_OK_HOSTS=yes
        export PS1="\n\[\033[1;36m\][\[\e]0;\u@\h: \w\a\]\u@\h:\w]\$\[\033[0m\] "
      '';
    };
    ansible = pkgs.mkShell { nativeBuildInputs = packages.ansible; };
  };
}
