Code.require_file("support/typescript_client.exs", __DIR__)
Code.require_file("support/child_environment.exs", __DIR__)

alias Wotex.Lab.Check.{ChildEnvironment, TypeScriptClient}

root = Path.expand("..", __DIR__)
target = Path.join(root, "clients/typescript")

{revision, 0} =
  System.cmd("git", ["-C", root, "rev-parse", "HEAD"],
    env: ChildEnvironment.scrubbed(),
    stderr_to_stdout: true
  )

files = TypeScriptClient.project!(root, String.trim(revision))

case System.argv() do
  ["--write"] ->
    Enum.each(files, fn {relative, content} ->
      path = Path.join(target, relative)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, content)
    end)

    IO.puts("generated @wotex/lab-client #{Jason.decode!(files["package.json"])["version"]}")

  ["--check"] ->
    :ok = TypeScriptClient.check_source!(target, files)

    {_, 0} =
      System.cmd("node", ["--test"],
        cd: target,
        env: ChildEnvironment.scrubbed(),
        into: IO.stream()
      )

    {pack, 0} =
      System.cmd("npm", ["pack", "--dry-run", "--json", "--ignore-scripts"],
        cd: target,
        env: ChildEnvironment.scrubbed(),
        stderr_to_stdout: true
      )

    [%{"files" => packed}] = Jason.decode!(pack)
    names = MapSet.new(packed, & &1["path"])

    Enum.each(~w(package.json README.md LICENSE dist/index.js dist/index.d.ts), fn required ->
      MapSet.member?(names, required) || raise "npm archive lacks #{required}"
    end)

    IO.puts("typescript client: generated sources, node tests and npm archive pass")

  _ ->
    raise "usage: mix run --no-start bin/generate_typescript_client.exs --check|--write"
end
