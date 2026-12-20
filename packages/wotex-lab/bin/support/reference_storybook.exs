# Run in the source Workbench before the archive harness removes Git.
alias WotexLabWorkbench.Documentation.StorybookBuilder

[work] = System.argv()
source = File.cwd!()
base_path = "/wotex/design-system/"

build = fn name ->
  {:ok, result} =
    StorybookBuilder.run(
      source: source,
      destination: Path.join(work, name),
      base_path: base_path
    )

  result.manifest
end

manifest = build.("storybook")
^manifest = build.("storybook-repeat")
