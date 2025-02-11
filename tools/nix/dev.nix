{ pkgs }:
with pkgs.buildPackages; [
  git git-lfs
  pkgs.vscode
  pkgs.nodejs
  pkgs.nushell
];
