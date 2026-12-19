# Builds the Hex archive without sibling path dependencies and verifies
# that it ships code, README.md, usage-rules.md, CHANGELOG.md, LICENSE and
# NOTICE only.
# Runs in the full gate: `mix run --no-start bin/check_archive.exs`.

Code.require_file("decision_consumers.exs", __DIR__)
Code.require_file("occurrence_archive.exs", __DIR__)
Code.require_file("model_interpreter.exs", __DIR__)

defmodule Wotex.Routines.Check.Archive do
  @moduledoc false

  @required ~w(mix.exs README.md usage-rules.md CHANGELOG.md LICENSE NOTICE)
  @forbidden ~w(docs test bin config priv/plts .check.exs .credo.exs .doctor.exs coveralls.json .agents .claude .codex AGENTS.md CLAUDE.md)

  @spec main() :: :ok
  def main do
    {opts, rest, invalid} =
      OptionParser.parse(System.argv(),
        strict: [
          occurrence_archive: [:string, :keep],
          occurrence_sha256: [:string, :keep],
          civil_consumer: :boolean,
          host_consumer: :boolean,
          composition_consumers: :boolean,
          continuation_consumers: :boolean,
          decision_consumers: :boolean,
          decision_time_consumers: :boolean,
          profile_consumers: :boolean,
          measurement_consumers: :boolean,
          model_consumer: :boolean,
          maude_path: [:string, :keep],
          maude_sha256: [:string, :keep]
        ]
      )

    if rest != [] or invalid != [], do: throw({:archive, "unsupported archive arguments"})
    version = Mix.Project.config()[:version]
    suffix = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
    temporary = Path.join(System.tmp_dir!(), "wotex_routines-archive-" <> suffix)
    File.mkdir!(temporary)
    archive = Path.join(temporary, "wotex_routines-#{version}.tar")

    result =
      try do
        producer =
          case Wotex.Routines.Check.OccurrenceArchive.select(opts) do
            {:ok, producer} -> producer
            {:error, reason} -> throw({:archive, reason})
          end

        interpreter =
          case Wotex.Routines.Check.ModelInterpreter.select(opts) do
            {:ok, interpreter} -> interpreter
            {:error, reason} -> throw({:archive, reason})
          end

        build!(archive)
        verify!(files(archive, temporary))
        consumers!(opts, producer, interpreter, archive, temporary)
        {:ok, sha256(archive)}
      catch
        :throw, {:archive, message} -> {:error, message}
      after
        File.rm_rf!(temporary)

        if opts[:host_consumer], do: IO.puts("host workspace cleanup: removed")
        if opts[:model_consumer], do: IO.puts("model workspace cleanup: removed")
        if opts[:composition_consumers], do: IO.puts("composition workspace cleanup: removed")

        if opts[:decision_consumers] || opts[:decision_time_consumers],
          do: IO.puts("decision workspace cleanup: removed")
      end

    case result do
      {:ok, digest} ->
        IO.puts("archive sha256: #{digest}")
        IO.puts("archive check passed")
        :ok

      {:error, message} ->
        IO.puts(:stderr, "archive check failed: " <> message)
        System.halt(1)
    end
  end

  defp consumers!(opts, producer, interpreter, archive, temporary) do
    if opts[:civil_consumer] == true and is_nil(producer),
      do: throw({:archive, "civil consumer requires an explicit producer archive"})

    if producer || opts[:host_consumer] || opts[:composition_consumers] ||
         opts[:continuation_consumers] ||
         opts[:decision_consumers] || opts[:decision_time_consumers] ||
         opts[:model_consumer] || opts[:profile_consumers] || opts[:measurement_consumers] do
      paths =
        artifacts!(
          producer,
          archive,
          temporary,
          opts[:profile_consumers] || opts[:measurement_consumers]
        )

      if producer,
        do: calendar_consumer!(producer, archive, paths, temporary, opts[:civil_consumer])

      if opts[:host_consumer], do: host_consumer!(archive, paths, temporary)
      if opts[:composition_consumers], do: composition_consumers!(archive, paths, temporary)
      if opts[:continuation_consumers], do: continuation_consumers!(archive, paths, temporary)

      if opts[:decision_consumers] do
        Wotex.Routines.Check.DecisionConsumers.run(archive, paths, temporary)
      end

      if opts[:decision_time_consumers] do
        Wotex.Routines.Check.DecisionConsumers.run(archive, paths, temporary, :time)
      end

      if interpreter, do: model_consumer!(archive, paths, temporary, interpreter)
      if opts[:measurement_consumers], do: measurement_consumers!(paths, temporary)
      if opts[:profile_consumers], do: profile_consumers!(paths, temporary)
    end

    :ok
  end

  defp artifacts!(producer, archive, temporary, profiles) do
    artifacts = Path.join(temporary, "artifacts")
    File.mkdir_p!(artifacts)

    roots = [
      {:wotex_routines, archive},
      {:wotex, build_sibling!("wotex", temporary)},
      {:wotex_continuum, build_sibling!("wotex-continuum", temporary)}
    ]

    roots =
      if profiles,
        do:
          roots ++
            [
              {:wotex_runtime, build_sibling!("wotex-runtime", temporary)},
              {:wotex_profiles, build_sibling!("wotex-profiles", temporary)}
            ],
        else: roots

    paths =
      Enum.map(roots, fn {app, archive} ->
        destination = Path.join(artifacts, Atom.to_string(app))
        unpack!(archive, destination)
        IO.puts("#{app} archive sha256: #{sha256(archive)}")
        {app, destination}
      end)

    if producer do
      destination = Path.join(artifacts, "ex_booking")
      File.mkdir!(destination)
      write_members!(producer.files, destination)
      IO.puts("ex_booking archive sha256: #{producer.sha256}")
      IO.puts("ex_booking members: #{length(producer.files)}, pinned: #{producer.pinned}")
      paths ++ [{:ex_booking, destination}]
    else
      paths
    end
  end

  defp measurement_consumers!(paths, temporary) do
    archive = build_sibling!("wotex-modbus", temporary)
    modbus = Path.join(temporary, "artifacts/wotex_modbus")
    unpack!(archive, modbus)
    IO.puts("wotex_modbus archive sha256: #{sha256(archive)}")

    cohort = [{:wotex_modbus, modbus} | paths]
    Enum.each(cohort, &verify_extracted_source!/1)

    for family <- ~w(registers pressure) do
      consumer = Path.join(temporary, family)
      tests = Path.join(consumer, "test")
      File.mkdir_p!(tests)

      dependencies =
        for {app, path} <- cohort,
            family == "pressure" or app not in [:wotex_routines, :wotex_continuum] do
          {app, [path: path, env: :prod, override: true]}
        end

      File.write!(Path.join(consumer, "mix.exs"), consumer_project(dependencies))
      File.write!(Path.join(tests, "test_helper.exs"), "ExUnit.start()\n")

      copy_fixture!(
        "test/support/archive/#{family}_consumer.exs",
        Path.join(tests, "measurement_test.exs")
      )

      copy_fixture!("test/support/archive/pressure.json", Path.join(consumer, "pressure.json"))

      if family == "pressure" do
        copy_fixture!("priv/vectors/wro-05-input.json", Path.join(consumer, "input.json"))
      end

      environment = [
        {"WOTEX_PATH_DEPS", nil},
        {"MIX_ENV", "test"},
        {"MIX_BUILD_PATH", nil},
        {"MIX_BUILD_ROOT", nil},
        {"MIX_DEPS_PATH", nil}
      ]

      run!(["deps.get"], consumer, environment)
      run!(["deps.get", "--check-locked"], consumer, environment)
      # Compile in a separate VM so the compiler cannot preload the driver
      # modules whose absence the refusal paths verify.
      run!(["compile", "--warnings-as-errors"], consumer, environment)
      run!(["test", "--no-compile", "--no-start", "--warnings-as-errors"], consumer, environment)
      IO.puts("#{family} consumer lock sha256: #{sha256(Path.join(consumer, "mix.lock"))}")
    end
  end

  defp verify_extracted_source!({app, extracted}) do
    name = app |> Atom.to_string() |> String.replace("_", "-")
    source = Path.expand("../../" <> name, __DIR__)

    files =
      Path.wildcard(Path.join(extracted, "**/*"), match_dot: true)
      |> Enum.filter(&File.regular?/1)
      |> Enum.map(&Path.relative_to(&1, extracted))

    verify!(files)

    for file <- files do
      if File.read!(Path.join(source, file)) != File.read!(Path.join(extracted, file)),
        do: throw({:archive, "archive differs from source for #{name}/#{file}"})
    end

    files
  end

  defp profile_consumers!(paths, temporary) do
    for family <- ~w(industrial research absent) do
      consumer = Path.join(temporary, "consumer-profile-" <> family)
      test_root = Path.join(consumer, "test")
      File.mkdir_p!(test_root)

      selected =
        if family == "absent",
          do: Enum.reject(paths, fn {app, _} -> app in [:wotex_profiles, :wotex_runtime] end),
          else: paths

      dependencies =
        Enum.map(selected, fn {app, path} -> {app, [path: path, env: :prod, override: true]} end)

      File.write!(Path.join(consumer, "mix.exs"), consumer_project(dependencies))
      File.write!(Path.join(test_root, "test_helper.exs"), "ExUnit.start()\n")

      source =
        if family == "absent", do: "profile_absent_consumer.exs", else: "profile_consumer.exs"

      copy_fixture!(
        "test/support/archive/" <> source,
        Path.join(test_root, "profile_consumer_test.exs")
      )

      copy_fixture!("priv/vectors/wro-05-input.json", Path.join(consumer, "input.json"))

      copy_fixture!(
        "priv/vectors/wro-05-input-execution.json",
        Path.join(consumer, "input-execution.json")
      )

      environment = [
        {"WOTEX_PATH_DEPS", nil},
        {"MIX_ENV", "test"},
        {"MIX_BUILD_PATH", nil},
        {"MIX_BUILD_ROOT", nil},
        {"MIX_DEPS_PATH", nil},
        {"WOTEX_ROUTINES_INPUT_FAMILY", family}
      ]

      IO.puts("profile consumer: " <> family)
      run!(["deps.get"], consumer, environment)
      run!(["compile", "--warnings-as-errors"], consumer, environment)
      run!(["test", "--warnings-as-errors"], consumer, environment)

      IO.puts(
        family <> " profile consumer lock sha256: " <> sha256(Path.join(consumer, "mix.lock"))
      )

      if family != "absent", do: profile_mutations!(paths, consumer, environment, family)
    end
  end

  defp profile_mutations!(paths, consumer, environment, family) do
    script = Path.join(consumer, "profile_mutations.exs")
    copy_fixture!("test/support/archive/profile_mutation_consumer.exs", script)
    baseline = profile_mutation_run!(consumer, environment, script, "baseline")

    unless baseline.status == 0 and baseline.result["total"] == 5 and
             baseline.result["failures"] == 0,
           do: throw({:archive, "profile mutation baseline failed: " <> family})

    mutations = [
      {"profile_identity", "observation_view.ex",
       "fact[\"profile_digest\"] == expected[\"profile_digest\"] and", "true and"},
      {"signed_floor", "input.ex", "Integer.floor_div(delta, 1000)", "div(delta, 1000)"}
    ]

    for {name, filename, from, to} <- mutations do
      source =
        paths
        |> Keyword.fetch!(:wotex_routines)
        |> Path.join("lib/wotex/routines/" <> filename)
        |> File.read!()

      unless length(String.split(source, from)) == 2,
        do: throw({:archive, "profile mutation site changed: " <> name})

      replacement = Path.join(consumer, "mutant-" <> filename)
      File.write!(replacement, String.replace(source, from, to, global: false))
      result = profile_mutation_run!(consumer, environment, script, replacement)

      unless result.status == 1 and result.result["total"] == baseline.result["total"] and
               result.result["failures"] > 0 and result.assertions["assertions"] > 0 and
               result.assertions["errors"] == 0,
             do:
               throw(
                 {:archive,
                  "profile mutation survived or harness failed: " <> family <> "/" <> name}
               )

      IO.puts(
        family <> "/" <> name <> ": #{result.result["failures"]} behavioral assertion failures"
      )
    end
  end

  defp profile_mutation_run!(consumer, environment, script, replacement) do
    {output, status} =
      System.cmd("mix", ["run", "--no-start", "--no-compile", script, replacement],
        cd: consumer,
        env: environment,
        stderr_to_stdout: true
      )

    result = profile_marker!(output, "PROFILE_RESULT=")
    assertions = profile_marker!(output, "PROFILE_ASSERTIONS=")
    %{status: status, result: result, assertions: assertions}
  end

  defp profile_marker!(output, prefix) do
    case output
         |> String.split("\n")
         |> Enum.find(&String.starts_with?(&1, prefix)) do
      nil ->
        IO.write(output)
        throw({:archive, "profile mutation process/formatter failed"})

      line ->
        line
        |> String.replace_prefix(prefix, "")
        |> JSON.decode!()
    end
  end

  defp continuation_consumers!(archive, paths, temporary) do
    for family <- ~w(source journal) do
      consumer = Path.join(temporary, "continuation-" <> family)
      tests = Path.join(consumer, "test")
      File.mkdir_p!(tests)

      dependencies =
        Enum.map(paths, fn {app, path} -> {app, [path: path, env: :prod, override: true]} end)

      File.write!(Path.join(consumer, "mix.exs"), consumer_project(dependencies))
      File.write!(Path.join(tests, "test_helper.exs"), "ExUnit.start()\n")

      copy_fixture!(
        "test/support/archive/continuation_#{family}_consumer.exs",
        Path.join(tests, "continuation_consumer_test.exs")
      )

      copy_fixture!(
        "test/support/archive/identity_consumer.exs",
        Path.join(tests, "identity_test.exs")
      )

      script = Path.join(consumer, "continuation_mutations.exs")
      copy_fixture!("test/support/archive/continuation_mutation_consumer.exs", script)

      environment = [
        {"WOTEX_PATH_DEPS", nil},
        {"MIX_ENV", "test"},
        {"MIX_BUILD_PATH", nil},
        {"MIX_BUILD_ROOT", nil},
        {"MIX_DEPS_PATH", nil},
        {"WOTEX_ROUTINES_CONSUMER_ROOT", consumer},
        {"WOTEX_ROUTINES_COMPILER_BASIS", "sha256:" <> sha256(archive)}
      ]

      IO.puts("continuation consumer: " <> family)
      run!(["deps.get"], consumer, environment)
      run!(["compile", "--warnings-as-errors"], consumer, environment)
      run!(["test", "--warnings-as-errors"], consumer, environment)

      IO.puts(
        family <> " continuation consumer lock sha256: " <> sha256(Path.join(consumer, "mix.lock"))
      )

      baseline = continuation_run!(consumer, environment, script, "baseline")

      unless baseline.status == 0 and baseline.result["total"] == 4 and
               baseline.result["failures"] == 0 and baseline.assertions["errors"] == 0 do
        IO.write(baseline.output)
        throw({:archive, "continuation mutation baseline failed: " <> family})
      end

      IO.puts(family <> " continuation mutation baseline: 4 cases, 0 failures, 0 errors")

      for {name, filename, changes} <- continuation_mutations() do
        source =
          paths
          |> Keyword.fetch!(:wotex_routines)
          |> Path.join("lib/wotex/routines/" <> filename)
          |> File.read!()

        changed =
          Enum.reduce(changes, source, fn {from, to}, bytes ->
            unless length(String.split(bytes, from)) == 2,
              do: throw({:archive, "continuation mutation site changed: " <> name})

            String.replace(bytes, from, to, global: false)
          end)

        replacement = Path.join(consumer, name <> ".ex")
        File.write!(replacement, changed)
        mutant = continuation_run!(consumer, environment, script, replacement)

        unless mutant.status == 1 and mutant.result["total"] == 4 and mutant.result["failures"] > 0 and
                 mutant.assertions["assertions"] > 0 and mutant.assertions["errors"] == 0 do
          IO.write(mutant.output)

          throw(
            {:archive,
             "continuation mutation survived or harness failed: " <> family <> "/" <> name}
          )
        end

        IO.puts(
          family <>
            "/" <>
            name <>
            ": #{mutant.result["failures"]} assertion failures, #{mutant.assertions["errors"]} errors across #{mutant.result["total"]} cases"
        )
      end
    end
  end

  defp continuation_run!(consumer, environment, script, replacement) do
    {output, status} =
      System.cmd("mix", ["run", "--no-start", "--no-compile", script, replacement],
        cd: consumer,
        env: environment,
        stderr_to_stdout: true
      )

    result = continuation_marker!(output, "CONTINUATION_RESULT=")
    assertions = continuation_marker!(output, "CONTINUATION_ASSERTIONS=")
    %{status: status, result: result, assertions: assertions, output: output}
  end

  defp continuation_marker!(output, prefix) do
    case output |> String.split("\n") |> Enum.find(&String.starts_with?(&1, prefix)) do
      nil ->
        IO.write(output)
        throw({:archive, "continuation process/formatter failed"})

      line ->
        line |> String.replace_prefix(prefix, "") |> JSON.decode!()
    end
  end

  defp continuation_mutations do
    fake_stages = """
    steps = Enum.map(steps, fn record ->
      if record["path"] == event["path"] do
        receipts = record["receipts"]
        admission = receipts["admission"] || %{ "ref" => "invented:charge", "digest" => receipts["satisfied"]["digest"], "outcome" => "held" }
        report = %{receipts["satisfied"] | "outcome" => "accepted"}
        record |> put_in(["receipts", "admission"], admission) |> put_in(["receipts", "handoff"], %{report | "outcome" => "marked"}) |> put_in(["receipts", "reported_match"], report) |> put_in(["receipts", "satisfied"], nil)
      else
        record
      end
    end)
    spent = Enum.flat_map(steps, fn record ->
      case record["receipts"]["admission"] do
        %{ "outcome" => "held", "ref" => ref } -> [%{ "original" => record["original"], "ref" => ref }]
        _ -> []
      end
    end)
    {:ok, %{run | "steps" => steps, "spent" => spent}}
    """

    refund = """
    steps = Enum.map(steps, fn record ->
      if record["path"] == event["path"], do: put_in(record, ["receipts", "admission"], nil), else: record
    end)
    spent = Enum.flat_map(steps, fn record ->
      case record["receipts"]["admission"] do
        %{ "outcome" => "held", "ref" => ref } -> [%{ "original" => record["original"], "ref" => ref }]
        _ -> []
      end
    end)
    {:ok, %{run | "steps" => steps, "spent" => spent}}
    """

    [
      {"root_creation", "kernel.ex",
       [
         {":ok <- correspondence(program, event, snapshot, prior, time),",
          "event <- if(event[\"kind\"] == \"resume\" and prior[\"original\"] == nil, do: %{event | \"kind\" => \"manual\"}, else: event),\n         :ok <- correspondence(program, event, snapshot, prior, time),"}
       ]},
      {"utc_elapsed", "kernel.ex",
       [
         {"run[\"clock_generation\"] != time[\"clock_generation\"]",
          "run[\"clock_generation\"] != ClockBasis.utc_generation(time)"}
       ]},
      {"fake_handoff", "satisfaction.ex", [{"{:ok, %{run | \"steps\" => steps}}", fake_stages}]},
      {"refunded_spend", "satisfaction.ex", [{"{:ok, %{run | \"steps\" => steps}}", refund}]},
      {"pending_omission", "collection.ex",
       [
         {"defp pending(entry, %{\"run\" => run}, time, profile, limits) do",
          "defp pending(entry, %{\"run\" => run} = result, time, profile, limits) do"},
         {"{:ok, proposals, states}\n    end\n  end\n\n  defp pending_bound",
          "proposals = Enum.filter(proposals, &(&1 in result[\"proposals\"]))\n      ids = Enum.map(proposals, & &1[\"step_original\"])\n      states = Enum.filter(states, &(&1[\"step_original\"] in ids))\n      {:ok, proposals, states}\n    end\n  end\n\n  defp pending_bound"}
       ]}
    ]
  end

  defp calendar_consumer!(producer, archive, paths, temporary, civil?) do
    consumer = Path.join(temporary, "consumer")
    test_root = Path.join(consumer, "test")
    File.mkdir_p!(test_root)

    booking = {:ex_booking, [path: Keyword.fetch!(paths, :ex_booking), env: :prod, override: true]}
    dependencies = [booking | verified_dependencies!(paths, "occurrence")]

    File.write!(Path.join(consumer, "mix.exs"), consumer_project(dependencies))

    copy_fixture!(
      "test/support/archive/occurrence_run.exs",
      Path.join(consumer, "occurrence_run.exs")
    )

    copy_fixture!(
      "test/support/archive/calendar_consumer.exs",
      Path.join(test_root, "calendar_consumer_test.exs")
    )

    if civil? do
      copy_fixture!(
        "test/support/archive/civil_consumer.exs",
        Path.join(test_root, "civil_consumer_test.exs")
      )

      copy_fixture!("test/support/civil_fixtures.exs", Path.join(consumer, "civil_fixtures.exs"))

      File.write!(Path.join(consumer, "civil_without_start.exs"), """
      false = Enum.any?(Application.started_applications(), fn {app, _, _} -> app in [:wotex_routines, :ex_booking, :tz] end)
      priv = :wotex_routines |> :code.priv_dir() |> List.to_string()
      corpus = priv |> Path.join("vectors/wro-01.json") |> File.read!() |> JSON.decode!()
      vector = priv |> Path.join("vectors/wro-03-civil.json") |> File.read!() |> JSON.decode!()
      {:ok, limits} = Wotex.Routines.Limits.new(corpus["limits"])
      {:ok, request} = Wotex.Routines.CivilRequest.new(vector["schedule"], vector["query"], Calendar.UTCOnlyTimeZoneDatabase, limits)
      {:ok, %{occurrences: [point]}} = Wotex.Routines.Civil.page(request, vector["time"], limits)
      false = Map.has_key?(point, "ordinal")
      "2026-07-15T09:00:00Z" = point["starts_at"]
      false = Enum.any?(Application.started_applications(), fn {app, _, _} -> app in [:wotex_routines, :ex_booking, :tz] end)
      IO.puts("Civil archive query without application startup passed.")
      """)
    end

    environment = [
      {"WOTEX_PATH_DEPS", nil},
      {"MIX_ENV", "test"},
      {"MIX_BUILD_PATH", nil},
      {"MIX_BUILD_ROOT", nil},
      {"MIX_DEPS_PATH", nil},
      {"WOTEX_ROUTINES_CONSUMER_ROOT", consumer},
      {"WOTEX_ROUTINES_PRODUCER_BASIS", "sha256:" <> producer.sha256},
      {"WOTEX_ROUTINES_COMPILER_BASIS", "sha256:" <> sha256(archive)}
    ]

    run!(["deps.get"], consumer, environment)
    run!(["compile", "--warnings-as-errors"], consumer, environment)

    if civil?,
      do:
        run!(
          ["run", "--no-start", "--no-compile", "civil_without_start.exs"],
          consumer,
          environment
        )

    family = if civil?, do: "civil", else: "calendar"
    run!(["run", "--no-start", "--no-compile", "occurrence_run.exs", family], consumer, environment)
    expected = if civil?, do: %{"calendar" => 10, "civil" => 11}, else: %{"calendar" => 10}

    unless JSON.decode!(File.read!(Path.join(consumer, "occurrence-completed"))) == expected,
      do: throw({:archive, "incomplete occurrence consumer"})

    IO.puts("consumer lock sha256: #{sha256(Path.join(consumer, "mix.lock"))}")
  end

  defp host_consumer!(archive, paths, temporary) do
    consumer = Path.join(temporary, "consumer-host")
    File.mkdir!(consumer)

    dependencies = verified_dependencies!(paths, "host")

    File.write!(Path.join(consumer, "mix.exs"), consumer_project(dependencies, [:mnesia]))

    for name <-
          ~w(decision_inputs decision_identity_consumer host_store host_inputs host_transaction host_consumer host_run host_recovery host_recovery_run) do
      file = name <> ".exs"
      copy_fixture!("test/support/archive/" <> file, Path.join(consumer, file))
    end

    environment = [
      {"WOTEX_PATH_DEPS", nil},
      {"MIX_ENV", "test"},
      {"MIX_BUILD_PATH", nil},
      {"MIX_BUILD_ROOT", nil},
      {"MIX_DEPS_PATH", nil},
      {"WOTEX_ROUTINES_CONSUMER_ROOT", consumer},
      {"WOTEX_ROUTINES_COMPILER_BASIS", "sha256:" <> sha256(archive)}
    ]

    run!(["deps.get"], consumer, environment)
    run!(["compile", "--warnings-as-errors"], consumer, environment)
    run!(["run", "--no-start", "--no-compile", "host_run.exs"], consumer, environment)
    run_recovery!(consumer, environment)
    IO.puts("host consumer lock sha256: #{sha256(Path.join(consumer, "mix.lock"))}")
  end

  defp run_recovery!(consumer, environment) do
    script = ["run", "--no-start", "--no-compile", "host_recovery_run.exs"]

    for point <-
          ~w(waiting reserve claim marked sent settled before-reserve before-claim before-handoff before-settle) do
      {output, status} =
        System.cmd("mix", script ++ ["interrupt", point],
          cd: consumer,
          env: environment,
          stderr_to_stdout: true
        )

      IO.write(output)

      unless status == 78 and File.regular?(Path.join(consumer, "interrupted-" <> point)) do
        throw({:archive, "unexpected host interruption at " <> point <> " (#{status})"})
      end
    end

    for check <- ["recover", "verify"] do
      run!(List.insert_at(script, -1, check), consumer, environment)

      unless File.read(Path.join(consumer, "host-" <> check <> "-count")) == {:ok, "10"} do
        throw({:archive, "incomplete host " <> check})
      end
    end
  end

  defp verified_dependencies!(paths, family) do
    for app <- [:wotex, :wotex_continuum, :wotex_routines] do
      path = Keyword.fetch!(paths, app)
      verify_members!(app, path, family)
      {app, [path: path, env: :prod, override: true]}
    end
  end

  defp verify_members!(app, path, family) do
    files = verify_extracted_source!({app, path})
    name = app |> Atom.to_string() |> String.replace("_", "-")
    source = Path.expand("../../" <> name, __DIR__)
    assets = if app == :wotex, do: ~w(priv/w3c), else: ~w(priv/schemas priv/vectors)

    expected =
      for dir <- ["lib" | assets],
          file <- Path.wildcard(Path.join([source, dir, "**/*"]), match_dot: true),
          File.regular?(file),
          do: Path.relative_to(file, source)

    unless Enum.sort(files) == Enum.sort([".formatter.exs" | @required] ++ expected),
      do: throw({:archive, "#{family} consumer member mismatch for #{name}"})

    IO.puts("#{app} #{family} consumer members verified: #{length(files)}")
  end

  defp composition_consumers!(archive, paths, temporary) do
    dependencies = verified_dependencies!(paths, "composition")

    groups = [
      {"source-trace",
       [
         "test/wotex/routines/correspondence_test.exs",
         "test/support/archive/basis_exchange_consumer.exs",
         "test/support/archive/procedure_source_consumer.exs"
       ], ["test/support/source_truth_oracle.exs", "test/support/source_transition_oracle.exs"]},
      {"private-journal",
       [
         "test/support/archive/journal_consumer.exs",
         "test/support/archive/procedure_journal_consumer.exs"
       ], []}
    ]

    Enum.each(groups, fn {name, tests, support} ->
      consumer = Path.join(temporary, "consumer-" <> name)
      test_root = Path.join(consumer, "test")
      File.mkdir_p!(test_root)

      File.write!(Path.join(consumer, "mix.exs"), consumer_project(dependencies))

      for relative <- support do
        support_root = Path.join(consumer, "support")
        File.mkdir_p!(support_root)
        copy_fixture!(relative, Path.join(support_root, Path.basename(relative)))
      end

      for file <- ~w(composition_procedure.json composition_run.exs) do
        copy_fixture!("test/support/archive/" <> file, Path.join(consumer, file))
      end

      Enum.each(Enum.with_index(tests), fn {relative, index} ->
        copy_fixture!(relative, Path.join(test_root, "consumer_#{index}_test.exs"))
      end)

      copy_fixture!(
        "test/support/archive/identity_consumer.exs",
        Path.join(test_root, "identity_test.exs")
      )

      environment = [
        {"WOTEX_PATH_DEPS", nil},
        {"MIX_ENV", "test"},
        {"MIX_BUILD_PATH", nil},
        {"MIX_BUILD_ROOT", nil},
        {"MIX_DEPS_PATH", nil},
        {"WOTEX_ROUTINES_CONSUMER_ROOT", consumer},
        {"WOTEX_ROUTINES_COMPILER_BASIS", "sha256:" <> sha256(archive)}
      ]

      IO.puts("composition consumer: #{name}")
      run!(["deps.get"], consumer, environment)
      run!(["compile", "--warnings-as-errors"], consumer, environment)

      run!(
        ["run", "--no-start", "--no-compile", "composition_run.exs", name],
        consumer,
        environment
      )

      IO.puts("#{name} consumer lock sha256: #{sha256(Path.join(consumer, "mix.lock"))}")
    end)
  end

  defp copy_fixture!(relative, destination) do
    source = Path.expand("../" <> relative, __DIR__)
    File.cp!(source, destination)
    IO.puts("#{relative} consumer source sha256: #{sha256(source)}")
  end

  defp model_consumer!(archive, paths, temporary, interpreter) do
    consumer = Path.join(temporary, "consumer-model")
    tests = Path.join(consumer, "test")
    File.mkdir_p!(tests)

    dependencies =
      verified_dependencies!(paths, "model") ++
        [{:ex_maude, "== 0.5.0"}, {:telemetry, "~> 1.2"}]

    File.write!(Path.join(consumer, "mix.exs"), consumer_project(dependencies))

    for name <- ~w(model_custody.exs model_workers.exs) do
      copy_fixture!("test/support/archive/" <> name, Path.join(tests, name))
    end

    copy_fixture!("test/support/archive/model_run.exs", Path.join(consumer, "model_run.exs"))
    copy_fixture!("test/support/archive/model_consumer.exs", Path.join(tests, "model_test.exs"))

    copy_fixture!(
      "test/support/archive/identity_consumer.exs",
      Path.join(tests, "identity_test.exs")
    )

    environment = [
      {"WOTEX_PATH_DEPS", nil},
      {"MIX_ENV", "test"},
      {"MIX_BUILD_PATH", nil},
      {"MIX_BUILD_ROOT", nil},
      {"MIX_DEPS_PATH", nil},
      {"EX_MAUDE_BUILD_CNODE", "0"},
      {"WOTEX_ROUTINES_CONSUMER_ROOT", consumer},
      {"WOTEX_ROUTINES_COMPILER_BASIS", "sha256:" <> sha256(archive)},
      {"WOTEX_ROUTINES_MAUDE_PATH", interpreter.path},
      {"WOTEX_ROUTINES_MAUDE_SHA256", interpreter.sha256}
    ]

    run!(["deps.get"], consumer, environment)
    run!(["compile", "--warnings-as-errors"], consumer, environment)
    run!(["run", "--no-start", "--no-compile", "model_run.exs"], consumer, environment)

    unless File.regular?(Path.join(consumer, "model-completed")),
      do: throw({:archive, "model consumer did not complete"})

    IO.puts("model interpreter sha256: #{interpreter.sha256} pinned=#{interpreter.pinned}")
    IO.puts("model consumer lock sha256: #{sha256(Path.join(consumer, "mix.lock"))}")
  end

  defp build_sibling!(name, temporary) do
    root = Path.expand("../../#{name}", __DIR__)
    archive = Path.join(temporary, name <> ".tar")
    run!(["hex.build", "--output", archive], root, [{"WOTEX_PATH_DEPS", nil}, {"MIX_ENV", "prod"}])
    archive
  end

  defp consumer_project(dependencies, applications \\ []) do
    """
    defmodule OccurrenceArchiveConsumer.MixProject do
      use Mix.Project
      def project, do: [app: :occurrence_archive_consumer, version: "0.0.0",
        elixir: "~> 1.18", deps: #{inspect(dependencies, limit: :infinity)}]
      def application, do: [extra_applications: #{inspect(applications)}]
    end
    """
  end

  defp unpack!(archive, destination) do
    File.mkdir_p!(destination)
    {:ok, outer} = :erl_tar.extract(String.to_charlist(archive), [:memory])
    {_, contents} = Enum.find(outer, fn {name, _} -> to_string(name) == "contents.tar.gz" end)
    {:ok, members} = :erl_tar.extract({:binary, contents}, [:compressed, :memory])

    write_members!(members, destination)
  end

  defp write_members!(members, destination) do
    Enum.each(members, fn {name, bytes} ->
      name = to_string(name)
      parts = Path.split(name)

      if Path.type(name) != :relative or ".." in parts,
        do: throw({:archive, "unsafe archive member"})

      path = Path.join(destination, name)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, bytes, [:exclusive])
    end)
  end

  defp run!(arguments, directory, environment) do
    {output, status} =
      System.cmd("mix", arguments, cd: directory, env: environment, stderr_to_stdout: true)

    IO.write(output)
    if status != 0, do: throw({:archive, "consumer/build command failed with #{status}"})
    :ok
  end

  defp build!(archive) do
    {output, status} =
      System.cmd("mix", ["hex.build", "--output", archive],
        env: [{"WOTEX_PATH_DEPS", nil}, {"MIX_ENV", "prod"}],
        stderr_to_stdout: true
      )

    IO.write(output)
    if status != 0, do: throw({:archive, "mix hex.build exited with #{status}"})
  end

  defp files(archive, temporary) do
    :ok = :erl_tar.extract(String.to_charlist(archive), cwd: String.to_charlist(temporary))
    contents = String.to_charlist(Path.join(temporary, "contents.tar.gz"))
    {:ok, entries} = :erl_tar.table(contents, [:compressed])
    Enum.map(entries, &to_string/1)
  end

  defp verify!(files) do
    missing = Enum.reject(@required, &(&1 in files))
    shipped = Enum.filter(files, &forbidden?/1)
    if missing != [], do: throw({:archive, "archive lacks " <> Enum.join(missing, ", ")})
    if shipped != [], do: throw({:archive, "archive ships " <> Enum.join(shipped, ", ")})
    :ok
  end

  defp forbidden?(file) do
    Enum.any?(@forbidden, &(file == &1 or String.starts_with?(file, &1 <> "/")))
  end

  defp sha256(path), do: Base.encode16(:crypto.hash(:sha256, File.read!(path)), case: :lower)
end

Wotex.Routines.Check.Archive.main()
