{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    platonicLib.url = "git+ssh://git@git.gay/princess/lib.nix.git";
  };
  outputs = inputs: let
    inherit (inputs.nixpkgs) lib;
    pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
    lib' = inputs.platonicLib.lib;

    inherit (builtins) toJSON dirOf baseNameOf;
    inherit (pkgs) writeText runCommand;
    inherit (lib.lists) head tail isList toList;
    inherit (lib.strings) concatStrings concatStringsSep optionalString;
    inherit (lib.trivial) isBool boolToString;
    inherit (lib.attrsets) mapAttrsToList mapAttrs hasAttrByPath getAttrFromPath;
    inherit (lib'.strings) firstToUpper;
    inherit (lib'.attrsets) flatMapAttrs;

    flakeHas = flake: n: o: optionalString (hasAttrByPath (toList n) flake) o;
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
        cpJSON = p: path: ''
          cp ${writeText (baseNameOf path) (toJSON (getAttrFromPath p flake))} ${path}
        '';
        maybeWriteJSON = p: path: given p ''
          mkdir -p ${dirOf path}
          ${cpJSON p path}
        '';
        maybeWriteJSONs = p: path: given p ''
          mkdir -p ${path}
          ${concatStrings (mapAttrsToList (n: v: cpJSON (p ++ [n]) "${path}/${n}.yaml") (getAttrFromPath p flake))}
        '';
      in runCommand "repo-files" {} ''
        mkdir -p $out
        ${given [ "sonar" "project" ] ''
          cp ${generateSonarProperties flake.sonar.project} $out/sonar-project.properties
        ''}
        ${maybeWriteJSONs [ "forgejo" "actions" ] "$out/.forgejo/workflows"}
        ${maybeWriteJSON [ "gitlab" "ci" ] "$out/.gitlab-ci.yml"}
      '';
      hook = flake: let
        given = flakeHas flake;
        files = generateFiles flake;
      in ''
        set -e
        nix-store --realise ${files.drvPath}
        [[ -d .forgejo ]] && chmod -R u+w .forgejo
        cp -rT --no-preserve=mode ${files} .
        ${given [ "sonar" "project" ] ''
          git add sonar-project.properties
        ''}
        ${given [ "forgejo" "actions" ] ''
          git add .forgejo/workflows
        ''}
        ${given [ "gitlab" "ci" ] ''
          git add .gitlab-ci.yml
        ''}
      '';
    };
  };
}
