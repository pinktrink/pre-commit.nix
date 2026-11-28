{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    platonicLib.url = "git+ssh://git@git.gay/princess/lib.nix.git";
  };
  outputs = inputs: let
    inherit (inputs.nixpkgs) lib;
    pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
    lib' = inputs.platonicLib.lib;

    inherit (builtins) toJSON;
    inherit (pkgs) writeText runCommand;
    inherit (lib.lists) head tail isList;
    inherit (lib.strings) concatStrings concatStringsSep optionalString;
    inherit (lib.trivial) isBool boolToString;
    inherit (lib.attrsets) mapAttrsToList mapAttrs hasAttr;
    inherit (lib'.strings) firstToUpper;
    inherit (lib'.attrsets) flatMapAttrs;

    flakeHas = flake: n: o: optionalString (hasAttr n flake) o;
    sonarValue = x: (
      if isBool x then boolToString
      else if isList x then concatStringsSep ","
      else toString
    ) x;
  in {
    lib = rec {
      generateSonarProperties = sonar: let
        flattened = mapAttrsToList (n: v: "sonar.${n}=${sonarValue v}") (flatMapAttrs (p: v: {
          ${concatStrings ([ (head p) ] ++ map firstToUpper (tail p))} = v;
        }) sonar);
      in writeText "sonar-project.properties" ''
        ${concatStringsSep "\n" flattened}
      '';
      generateForgejoActions = mapAttrs (n: v: writeText "${n}.yaml" (toJSON v));
      generateFiles = flake: let
        given = flakeHas flake;
      in runCommand "repo-files" {} ''
        mkdir -p $out
        ${given "sonar" ''
          cp ${generateSonarProperties flake.sonar} $out/sonar-project.properties
        ''}
        ${given "forgejoActions" ''
          mkdir -p $out/.forgejo/workflows
          ${concatStrings (mapAttrsToList (n: v: ''
            cp ${v} $out/.forgejo/workflows/${n}.yaml
          '') (generateForgejoActions flake.forgejoActions))}
        ''}
      '';
      hook = flake: let
        given = flakeHas flake;
        files = generateFiles flake;
      in ''
        set -e
        nix-store --realise ${files.drvPath}
        [[ -d .forgejo ]] && chmod -R u+w .forgejo
        cp -rT --no-preserve=mode ${files} .
        ${given "sonar" ''
          git add sonar-project.properties
        ''}
        ${given "forgejoActions" ''
          git add .forgejo/workflows
        ''}
      '';
    };
  };
}
