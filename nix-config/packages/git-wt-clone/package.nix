{
  lib,
  stdenvNoCC,
  writeShellApplication,
  git,
  coreutils,
}:
let
  app = writeShellApplication {
    name = "git-wt-clone";
    runtimeInputs = [
      git
      coreutils
    ];
    text = lib.removePrefix "#!/usr/bin/env bash\n" (builtins.readFile ./bin/git-wt-clone);
  };
in
stdenvNoCC.mkDerivation {
  pname = "git-wt-clone";
  version = "1.0.0";

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 ${app}/bin/git-wt-clone $out/bin/git-wt-clone
    install -Dm755 ${./share/git-wt-clone/new-worktree.sh} $out/share/git-wt-clone/new-worktree.sh
    install -Dm755 ${./share/git-wt-clone/sync-shared.sh} $out/share/git-wt-clone/sync-shared.sh
    runHook postInstall
  '';

  meta = {
    description = "Clone a git repository into a bare-repo worktree wrapper";
    mainProgram = "git-wt-clone";
    platforms = lib.platforms.all;
  };
}
