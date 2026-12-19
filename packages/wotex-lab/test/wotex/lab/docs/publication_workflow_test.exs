defmodule Wotex.Lab.Docs.PublicationWorkflowTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Test.ChildEnvironment

  @moduletag :tmp_dir

  @workflow Path.expand("../../../../../../.github/workflows/documentation.yml", __DIR__)

  setup_all do
    workflow = YamlElixir.read_from_file!(@workflow)
    build = workflow["jobs"]["build"]
    steps = build["steps"]
    preflight = Enum.find(steps, &(&1["name"] == "Build and preflight the complete publication"))
    %{script: preflight["run"], steps: steps, workflow: workflow}
  end

  test "the existing push and scheduled builds resolve fresh sources", %{
    script: script,
    tmp_dir: root
  } do
    revision = repository!(root)

    for {event, requested, expected} <- [
          {"push", "", "rolling"},
          {"schedule", "", "rolling"},
          {"pull_request", "", "release"},
          {"workflow_dispatch", "rolling", "rolling"},
          {"workflow_dispatch", "release", "release"}
        ] do
      for {repo, base} <- [{"consumer", "/consumer/docs/"}, {"owner.github.io", "/docs/"}] do
        assert {arguments, 0} = select_profile(script, root, event, requested, repo)
        ["wotex_lab.docs.build" | args] = String.split(arguments, "\n", trim: true)
        options = Map.new(Enum.chunk_every(args, 2), fn [key, value] -> {key, value} end)
        assert length(args) == 2 * map_size(options)
        assert options["--profile"] == expected
        assert options["--base-path"] == base
        assert options["--generation-id"] == revision
        assert options["--destination"] == Path.join(root, "_site")
        assert options["--repository"] == root

        assert options["--storybook-source"] ==
                 Path.join(root, "packages/wotex-lab/hosts/workbench")

        assert options["--canonical-origin"] == "https://owner.github.io"
      end
    end

    for {event, requested} <- [{"workflow_dispatch", "unknown"}, {"unknown", ""}] do
      assert {"", 1} = select_profile(script, root, event, requested, "consumer")
    end
  end

  test "a rolling dispatch can only build the default branch", ctx do
    checkout = Enum.find(ctx.steps, &(&1["name"] == "Checkout Wotex"))

    assert checkout["with"]["ref"] ==
             "${{ github.event_name == 'workflow_dispatch' && inputs.profile == 'rolling' && 'refs/heads/main' || '' }}"

    root = ctx.tmp_dir
    main = repository!(root)
    git!(root, ["checkout", "--quiet", "-b", "preview"])
    tip = commit!(root)
    refute tip == main

    assert {"", 1} = select_profile(ctx.script, root, "workflow_dispatch", "rolling", "consumer")
    assert {"", 1} = select_profile(ctx.script, root, "push", "", "consumer")
    assert {"", 1} = select_profile(ctx.script, root, "schedule", "", "consumer")
    assert {args, 0} = select_profile(ctx.script, root, "pull_request", "", "consumer")
    assert args =~ tip
    assert git!(root, ["rev-parse", "main"]) == main
  end

  test "the complete publication must pass its browser suite before artifact upload",
       %{steps: steps, workflow: workflow} do
    assert workflow["jobs"]["build"]["permissions"] == %{"contents" => "read"}
    build = Enum.find_index(steps, &(&1["name"] == "Build and preflight the complete publication"))
    step = Enum.at(steps, build + 1)
    assert step["run"] =~ "test/e2e/documentation_publication_test.exs"
    assert step["run"] =~ "--include documentation_publication"
    assert step["env"]["WOTEX_LAB_DOCUMENTATION_ARTIFACT"] == "${{ github.workspace }}/_site"
    assert step["env"]["WOTEX_LAB_E2E"] == "1"
    assert step["env"]["WOTEX_LAB_DOCUMENTATION"] == "1"
    refute step["continue-on-error"]
    assert Enum.at(steps, build + 2)["uses"] =~ "actions/upload-pages-artifact@"
  end

  defp repository!(root) do
    git!(root, ["init", "--quiet", "--initial-branch=main"])
    commit!(root)
  end

  defp commit!(root) do
    git!(root, [
      "-c",
      "user.name=Fixture",
      "-c",
      "user.email=fixture@example.invalid",
      "commit",
      "--allow-empty",
      "--quiet",
      "-m",
      "docs: Record a guide"
    ])

    git!(root, ["rev-parse", "HEAD"])
  end

  defp git!(root, args) do
    {output, 0} = System.cmd("git", ["-C", root | args], env: ChildEnvironment.cleared())
    String.trim(output)
  end

  # Use a disposable checkout. Only Git, Bash builtins and a stand-in that
  # prints the Mix arguments are available to the workflow script.
  defp select_profile(script, root, event, requested, repo) do
    env =
      ChildEnvironment.cleared() ++
        [
          {"PATH", ""},
          {"GITHUB_EVENT_NAME", event},
          {"REQUESTED_PROFILE", requested},
          {"GIT_BIN", System.find_executable("git")},
          {"GITHUB_REPOSITORY", "owner/" <> repo},
          {"GITHUB_REPOSITORY_OWNER", "owner"},
          {"GITHUB_WORKSPACE", root},
          {"GITHUB_SHA", String.duplicate("a", 40)}
        ]

    capture = "git() { \"$GIT_BIN\" \"$@\"; }\nmix() { printf '%s\\n' \"$@\"; }\n"

    System.cmd("bash", ["--noprofile", "--norc", "-c", capture <> script],
      env: env,
      stderr_to_stdout: true
    )
  end
end
