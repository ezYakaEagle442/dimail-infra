{ pkgs }:
with pkgs.buildPackages; [
  tflint
  pkgs.terraform
];
