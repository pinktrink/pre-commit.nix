Pre-commit hooks to generate specific files from nix flake outputs.

Currently supported outputs:
* `sonar` -> `sonar-project.properties`: A nested attribute set. All levels of nesting will have their attributes combined with each level after the first having its first letter uppercased: `{ project.name = "MyProject"; }` -> `sonar.projectName=MyProject`. Lists will be joined by `,`, and booleans will be converted to their string form, i.e. `true` or `false`.
* `forgejoActions.<name>` -> `.forgejo/workflows/<name>.yaml`

Add the following input into your flake:

```
pre-commit.url = "github:pinktrink/pre-commit.nix";
```

the following output:

```
pre-commit = inputs.pre-commit.lib.hook self;
```

and the following into your pre-commit hook:

```
eval "$(nix eval .#pre-commit --raw)"
```
