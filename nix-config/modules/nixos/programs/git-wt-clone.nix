{ pkgs, ... }:
{
  users.users.cubo.packages = [
    (pkgs.callPackage ../../../packages/git-wt-clone/package.nix { })
  ];
}
