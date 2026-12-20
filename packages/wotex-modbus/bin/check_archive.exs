Code.require_file("archive_inputs.exs", __DIR__)

defmodule Wotex.Modbus.Check.Archive do
  @moduledoc false

  alias Wotex.Modbus.Check.ArchiveInputs

  @version "0.1.0"
  @candidate_packages %{wotex: "0.1.0", wotex_runtime: "0.1.0", wotex_modbus: @version}
  @released_packages [:decimal, :ex_json_schema, :jason, :telemetry]

  @outer ["VERSION", "CHECKSUM", "metadata.config", "contents.tar.gz"]

  @present [
    "mix.exs",
    "CHANGELOG.md",
    "LICENSE",
    "NOTICE",
    "README.md",
    "usage-rules.md",
    "priv/fixtures/contract-v1.json",
    "priv/fixtures/wotex-integration-v1.json",
    "priv/fixtures/register_codec/contract.json",
    "priv/fixtures/register_codec/configuration.schema.json",
    "lib/wotex/modbus.ex",
    "lib/wotex/modbus/transport.ex",
    "lib/wotex/modbus/register_codec.ex",
    "lib/wotex/modbus/register_codec/driver.ex",
    "lib/wotex/modbus/register_codec/host.ex",
    "lib/wotex/modbus/register_codec/host/configuration.ex",
    "lib/wotex/modbus/register_codec/host/control.ex",
    "lib/wotex/modbus/register_codec/host/slot.ex"
  ]

  # Documentation lives in the monorepo `docs/` tree and reaches consumers through
  # HexDocs; no `docs` or `tasks` path may ship in the archive.
  @absent [
    ".check.exs",
    ".agents",
    ".claude",
    ".codex",
    ".elixir_ls",
    ".git",
    ".github",
    "AGENTS.md",
    "CLAUDE.md",
    "_build",
    "bin",
    "cover",
    "deps",
    "doc",
    "docs",
    "priv/plts",
    "tasks",
    "test"
  ]

  @consumer_verification ~S"""
  defmodule WotexModbusArchiveCredentials do
    @behaviour Wotex.Runtime.Credentials

    @impl Wotex.Runtime.Credentials
    def resolve(
          %{names: ["none"], definitions: %{"none" => %{"scheme" => "nosec"}}},
          _form,
          _context,
          nil
        ),
        do: {:ok, nil}

    def resolve(_, _, _, _), do: {:error, :unexpected_security}
  end

  defmodule WotexModbusArchiveVerification do
    alias Wotex.Modbus.{Codec, Command, Mapping, RegisterCodec}
    alias Wotex.Runtime.{BindingProfile, ConsumedThing, Context, Result}

    def run do
      assert_application_free!()
      assert_isolated_code!()
      assert_pure_boundaries!()
      assert_register_codec!()
      assert_runtime_read!()
      assert_runtime_write!()
      assert_lost_write_response!()
      assert_runtime_action!()
      assert_invalid_route!()
      IO.puts("candidate archive consumer exercised native and Runtime Modbus boundaries")
    end

    defp assert_application_free! do
      for application <- [:wotex, :wotex_runtime, :wotex_modbus] do
        unless Application.load(application) in [:ok, {:error, {:already_loaded, application}}] do
          raise "cannot load candidate application #{application}"
        end

        unless Application.spec(application, :mod) in [nil, [], :undefined] do
          raise "candidate application #{application} defines a callback"
        end
      end
    end

    defp assert_isolated_code! do
      consumer = System.fetch_env!("WOTEX_ARCHIVE_CONSUMER_ROOT")
      archives = Path.join([consumer, ".mix", "archives"])
      ^archives = Mix.path_for(:archives)
      [] = File.ls!(archives)

      source_roots =
        ~w(WOTEX_SOURCE_ROOT WOTEX_RUNTIME_SOURCE_ROOT WOTEX_CORE_SOURCE_ROOT)
        |> Enum.map(&System.fetch_env!/1)

      for module <- [Wotex, Wotex.Runtime.ConsumedThing, Wotex.Runtime.Codec.Beam,
                     Wotex.Modbus, RegisterCodec, Wotex.Modbus.RegisterCodec.Host,
                     Wotex.Modbus.RegisterCodec.Driver, Jason] do
        beam = module |> :code.which() |> List.to_string()

        unless String.starts_with?(beam, Path.join(consumer, "_build")) do
          raise "#{inspect(module)} did not load from the isolated consumer"
        end

        if Enum.any?(source_roots, &String.contains?(beam, &1)) do
          raise "#{inspect(module)} loaded from a source checkout"
        end
      end
    end

    defp assert_pure_boundaries! do
      profile = Wotex.Modbus.profile()
      unless BindingProfile.id(profile) == :modbus, do: raise("wrong archive profile")

      {:ok, command} = Command.new(:read_holding_registers, 10, 1, 1)
      {:ok, bytes} = Codec.encode(command, 7)

      unless bytes == <<7::16, 0::16, 6::16, 1, 3, 0, 10, 0, 1>> do
        raise "archive command encoding changed"
      end

      form = %{
        "href" => "modbus+tcp://127.0.0.1/1/11?quantity=1",
        "modv:entity" => "HoldingRegister",
        "example:extension" => %{"retain" => [false, 0, nil]}
      }

      {:ok, mapping} = Mapping.command(form, :readproperty)
      unless mapping.command == command, do: raise("archive mapping changed")

      unless Wotex.Form.to_map(mapping.form)["example:extension"] ==
               %{"retain" => [false, 0, nil]} do
        raise "archive mapping lost a Form extension"
      end
    end

    defp assert_register_codec! do
      # The isolated --no-start consumer prunes unused OTP code paths on the
      # minimum toolchain. Fixture hashing explicitly restores its own path.
      Mix.ensure_application!(:crypto)
      {:ok, _} = Application.ensure_all_started(:crypto)
      {:error, %Wotex.Runtime.Implementation.Error{code: :invalid_configuration}} =
        Wotex.Modbus.RegisterCodec.Host.start_link(%{})
      %{restart: :temporary} = Wotex.Modbus.RegisterCodec.Host.child_spec(%{})
      configuration = %{"registers" => 1, "byte_order" => "big", "word_order" => "big",
                        "scale" => -2, "signed" => false}
      :ok = RegisterCodec.validate_configuration(configuration, RegisterCodec.configuration_schema())
      {:ok, %{"type" => "decimal", "coefficient" => "123", "exponent" => -1}} =
        RegisterCodec.decode(<<0x12, 0x30>>, %{"format" => "packed-bcd-v1"}, configuration)
      {:error, :invalid_input} =
        RegisterCodec.decode(<<0xFF, 0xFF>>, %{"format" => "packed-bcd-v1"}, configuration)

      priv = :wotex_modbus |> :code.priv_dir() |> List.to_string()
      for {file, reference} <- [{"contract.json", RegisterCodec.contract()},
                               {"configuration.schema.json", RegisterCodec.configuration_schema()}] do
        bytes = File.read!(Path.join([priv, "fixtures", "register_codec", file]))
        digest = Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
        unless reference["sha256"] == digest, do: raise("archive codec reference mismatch")
      end
    end

    defp assert_runtime_read! do
      {peer, port} =
        start_peer(fn 1, <<3, 0, 10, 0, 1>> ->
          <<3, 2, 0, 42>>
        end)

      consumed = consumed(:property, property_form(port))
      {:ok, context} = Context.new(request_id: "archive-read")

      {:ok,
       %Result{
         request_id: "archive-read",
         operation: :readproperty,
         payload: [42],
         metadata: %{function: 3}
       }} = ConsumedThing.read_property(consumed, "reading", context)

      :ok = Task.await(peer, 3000)
    end

    defp assert_runtime_write! do
      {peer, port} =
        start_peer(fn 1, <<6, 0, 10, 0, 42>> ->
          <<6, 0, 10, 0, 42>>
        end)

      consumed = consumed(:property, property_form(port))
      {:ok, context} = Context.new(request_id: "archive-write")

      {:ok,
       %Result{
         request_id: "archive-write",
         operation: :writeproperty,
         payload: :written,
         metadata: %{function: 6}
       }} = ConsumedThing.write_property(consumed, "reading", 42, context)

      :ok = Task.await(peer, 3000)
    end

    defp assert_lost_write_response! do
      {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])

      try do
        {:ok, port} = :inet.port(listener)
        consumed = consumed(:property, property_form(port))
        {:ok, write} = Context.new(request_id: "unanswered-write")
        {:ok, read} = Context.new(request_id: "explicit-read")

        # Consume the entire write and withhold the acknowledgement. Half-close
        # so the peer can detect a second request on the original connection.
        first =
          exchange(listener, fn socket ->
            {:ok, <<_::16, 0::16, 6::16, 1, 6, 10::16, 42::16>>} =
              :gen_tcp.recv(socket, 12, 2000)

            :ok = :gen_tcp.shutdown(socket, :write)
          end)

        {:error, %Wotex.Runtime.Error{class: :permanent} = error} =
          ConsumedThing.write_property(consumed, "reading", 42, write)

        :stop =
          Wotex.Runtime.Retry.decision(:writeproperty, error,
            attempt: 1, max_attempts: 2, idempotent?: true
          )

        :ok = Task.await(first, 3000)
        {:error, :timeout} = :gen_tcp.accept(listener, 0)

        # A separate read may observe a different value. It cannot resolve the
        # missing write receipt or justify issuing another write.
        second =
          exchange(listener, fn socket ->
            {:ok, <<tx::16, 0::16, 6::16, 1, 3, 10::16, 1::16>>} =
              :gen_tcp.recv(socket, 12, 2000)

            :ok = :gen_tcp.send(socket, <<tx::16, 0::16, 5::16, 1, 3, 2, 17::16>>)
          end)

        {:ok, %Result{request_id: "explicit-read", operation: :readproperty, payload: [17]}} =
          ConsumedThing.read_property(consumed, "reading", read)

        :ok = Task.await(second, 3000)
        {:error, :timeout} = :gen_tcp.accept(listener, 0)
        IO.puts("installed Modbus peer observed one unanswered write and one explicit read")
      after
        :gen_tcp.close(listener)
      end
    end

    defp exchange(listener, handler) do
      Task.async(fn ->
        {:ok, socket} = :gen_tcp.accept(listener, 2000)

        try do
          :ok = handler.(socket)
          {:error, :closed} = :gen_tcp.recv(socket, 0, 2000)
          :ok
        after
          :gen_tcp.close(socket)
        end
      end)
    end

    defp assert_runtime_action! do
      {peer, port} =
        start_peer(fn 1, <<6, 0, 10, 0, 42>> ->
          <<6, 0, 10, 0, 42>>
        end)

      form = %{
        "href" => "modbus+tcp://127.0.0.1:#{port}/1/11?quantity=1",
        "modv:function" => "writeSingleHoldingRegister"
      }

      consumed = consumed(:action, form)
      {:ok, context} = Context.new(request_id: "archive-action")

      {:ok,
       %Result{
         request_id: "archive-action",
         operation: :invokeaction,
         payload: :written,
         metadata: %{function: 6}
       }} = ConsumedThing.invoke_action(consumed, "write", 42, context)

      :ok = Task.await(peer, 3000)
    end

    defp assert_invalid_route! do
      consumed =
        consumed(:property, %{
          "href" => "modbus+tcp://localhost/1/11?quantity=1",
          "modv:entity" => "HoldingRegister"
        })

      {:ok, context} = Context.new(request_id: "archive-invalid")

      {:error,
       %Wotex.Runtime.Error{
         class: :permanent,
         details: %{cause: %{code: :invalid_host}}
       }} = ConsumedThing.read_property(consumed, "reading", context)
    end

    defp property_form(port) do
      %{
        "href" => "modbus+tcp://127.0.0.1:#{port}/1/11?quantity=1",
        "modv:entity" => "HoldingRegister"
      }
    end

    defp consumed(kind, form) do
      affordances =
        case kind do
          :property -> %{"properties" => %{"reading" => %{"forms" => [form]}}}
          :action -> %{"actions" => %{"write" => %{"forms" => [form]}}}
        end

      input =
        Map.merge(
          %{
            "@context" => Wotex.td_context_1_1(),
            "title" => "Candidate archive Modbus Thing",
            "securityDefinitions" => %{"none" => %{"scheme" => "nosec"}},
            "security" => ["none"]
          },
          affordances
        )

      {:ok, description} = Wotex.ThingDescription.from_map(input)

      {:ok, consumed} =
        ConsumedThing.new(description,
          profiles: [Wotex.Modbus.profile()],
          transports: %{modbus: {Wotex.Modbus.Transport, [timeout: 1000]}},
          credentials: {WotexModbusArchiveCredentials, nil}
        )

      consumed
    end

    defp start_peer(handler) do
      {:ok, listener} =
        :gen_tcp.listen(0, [:binary, active: false, reuseaddr: true, ip: {127, 0, 0, 1}])

      {:ok, {_, port}} = :inet.sockname(listener)

      peer =
        Task.async(fn ->
          {:ok, socket} = :gen_tcp.accept(listener, 2000)
          :ok = :gen_tcp.close(listener)

          try do
            {:ok, <<transaction::16, 0::16, length::16>>} = :gen_tcp.recv(socket, 6, 2000)
            {:ok, <<unit, payload::binary>>} = :gen_tcp.recv(socket, length, 2000)
            response = handler.(unit, payload)

            :ok =
              :gen_tcp.send(
                socket,
                <<transaction::16, 0::16, byte_size(response) + 1::16, unit,
                  response::binary>>
              )
          after
            :gen_tcp.close(socket)
          end
        end)

      {peer, port}
    end
  end

  WotexModbusArchiveVerification.run()
  Code.require_file("archive_owner.exs", __DIR__)
  Code.require_file("archive_exchange.exs", __DIR__)
  IO.puts("installed Modbus codec refused revoked startup and output, then accepted generation 2")
  """

  @spec main() :: :ok
  def main do
    {optional, argv} = register_check!(System.argv())
    {emit, selection} = ArchiveInputs.selection!(argv)

    source_root = File.cwd!()

    roots = %{
      wotex: dependency_source!(:wotex),
      wotex_runtime: dependency_source!(:wotex_runtime),
      wotex_modbus: source_root
    }

    suffix = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
    work = Path.join(System.tmp_dir!(), "wotex-modbus-archive." <> suffix)
    File.mkdir!(work)

    result =
      try do
        File.chmod!(work, 0o700)
        # Mix derives relative priv links from its physical working directory.
        # Use the same path for explicit build/dependency directories on systems
        # where the temporary directory has an alias (macOS /var, for example).
        physical_work = File.cd!(work, fn -> File.cwd!() end)
        verify(roots, physical_work, emit, selection, optional)
      catch
        :throw, {:violation, message} -> {:violation, message}
      after
        File.rm_rf!(work)
      end

    report(result)
  end

  defp dependency_source!(dependency) do
    case Map.fetch(Mix.Project.deps_paths(), dependency) do
      {:ok, path} -> Path.expand(path)
      :error -> violation("development dependency #{dependency} is not resolved")
    end
  end

  # This is an explicit test operator input. The ordinary archive and
  # --emit-exchange paths never load or invoke the live consumer.
  defp register_check!(["--linux-register", path, sha, "--candidates" | pins]) do
    with :absolute <- Path.type(path),
         true <- Regex.match?(~r/\A[a-f0-9]{64}\z/, sha),
         {:ok, %{type: :regular, size: size}} when size in 1..131_072 <- File.lstat(path),
         {:ok, bytes} when is_binary(bytes) and byte_size(bytes) == size <-
           File.open(path, [:read, :binary], &IO.binread(&1, size + 1)),
         ^sha <- Base.encode16(:crypto.hash(:sha256, bytes), case: :lower) do
      {{sha, bytes}, ["--candidates" | pins]}
    else
      _ -> raise ArgumentError, "invalid isolated register approval or pin"
    end
  end

  defp register_check!(["--linux-register" | _]),
    do:
      raise(
        ArgumentError,
        "expected --linux-register FILE SHA256 --candidates DIR CORE RUNTIME MODBUS"
      )

  defp register_check!(args), do: {nil, args}

  defp verify(roots, work, emit, selection, optional) do
    repository = Path.join(work, "repository")
    tarballs = Path.join(repository, "tarballs")
    unpacked = Path.join(work, "unpacked")
    outer = Path.join(work, "outer")
    consumer = Path.join(work, "consumer")
    private_key = Path.join(work, "registry-private.pem")

    archives =
      Map.new(@candidate_packages, fn {package, version} ->
        {package, Path.join(tarballs, "#{package}-#{version}.tar")}
      end)

    File.mkdir_p!(tarballs)

    Enum.each(archives, fn {package, archive} ->
      case selection do
        :build -> build_archive!(Map.fetch!(roots, package), archive)
        {dir, pins} -> ArchiveInputs.copy_pinned!(dir, archive, Map.fetch!(pins, package))
      end
    end)

    inputs =
      Map.new(archives, fn {app, archive} ->
        manifest = ArchiveInputs.inspect!(app, archive, Map.fetch!(roots, app))
        {Atom.to_string(app), manifest}
      end)

    fetch_released_packages!(Map.fetch!(roots, :wotex_modbus), tarballs)
    unpack!(Map.fetch!(archives, :wotex_modbus), outer, unpacked)
    verify_outer!(outer)
    verify_metadata!(outer)
    verify_contents!(unpacked, Map.values(roots))
    verify_notice!(unpacked)
    write_private_key!(private_key)
    build_registry!(Map.fetch!(roots, :wotex_modbus), repository, private_key)

    lock_digest =
      with_registry(repository, work, fn repository_url ->
        write_consumer!(consumer)
        exercise_consumer!(consumer, repository_url, repository, inputs, roots, optional)
      end)

    for app <- ~w(wotex wotex_runtime wotex_modbus)a do
      IO.write("#{app} archive sha256: #{digest(Map.fetch!(archives, app))}\n")
    end

    IO.write("consumer lock sha256: #{lock_digest}\n")
    IO.write("candidate archives installed through an isolated Hex registry\n")
    report_exchange!(consumer, inputs, lock_digest, emit)
    if optional, do: report_register!(consumer, inputs, lock_digest, optional)

    :ok
  end

  defp report_register!(consumer, inputs, lock, {pin, _}) do
    path = Path.join(consumer, "register-check.json")
    %{type: :regular, size: size} = File.lstat!(path)
    true = size in 1..131_072
    archives = Map.new(inputs, fn {name, file} -> {name, file["sha256"]} end)
    bytes = File.read!(path)

    %{
      "schema" => "wotex.register-check-result@1",
      "approved" => ^pin,
      "archives" => ^archives,
      "lock_sha256" => ^lock
    } = JSON.decode!(bytes)

    IO.write(["REGISTER_CHECK=", bytes, "\n"])
  end

  defp report_exchange!(consumer, inputs, lock_digest, emit) do
    captured = Path.join(consumer, "installed-exchanges.json")
    %{type: :regular, size: size} = File.lstat!(captured)
    true = size in 1..131_072
    %{"streams" => streams, "modules" => modules} = exchange = JSON.decode!(File.read!(captured))
    [7, 5] = Enum.map(streams, &length/1)

    archives =
      Map.new(inputs, fn {app, data} ->
        count = map_size(Map.fetch!(modules, app))
        true = count > 0
        IO.write("#{app} verified #{data["files"]} files and #{count} installed modules\n")
        {app, Map.take(data, ~w(files sha256))}
      end)

    if emit do
      record = Map.merge(exchange, %{"archives" => archives, "lock_sha256" => lock_digest})
      IO.write(["INSTALLED_EXCHANGE=", Base.encode64(JSON.encode!(record)), "\n"])
    end
  end

  defp build_archive!(root, archive) do
    run!("mix", ["hex.build", "--output", archive], root, package_environment())

    unless File.regular?(archive) do
      violation("Hex archive build did not produce #{Path.basename(archive)}")
    end
  end

  defp fetch_released_packages!(source_root, tarballs) do
    lock = Mix.Dep.Lock.read(Path.join(source_root, "mix.lock"))

    Enum.each(@released_packages, fn package ->
      version = locked_hex_version!(lock, package)

      run!(
        "mix",
        ["hex.package", "fetch", Atom.to_string(package), version, "--output", tarballs],
        source_root,
        package_environment()
      )
    end)
  end

  defp locked_hex_version!(lock, package) do
    case Map.fetch(lock, package) do
      {:ok, {:hex, ^package, version, _, _, _, "hexpm", _}} -> version
      _ -> violation("#{package} is not locked to a public Hex package")
    end
  end

  defp unpack!(archive, outer, unpacked) do
    File.mkdir_p!(outer)
    File.mkdir_p!(unpacked)
    extract!(archive, outer, [])
    extract!(Path.join(outer, "contents.tar.gz"), unpacked, [:compressed])
  end

  defp extract!(archive, destination, options) do
    case :erl_tar.extract(
           String.to_charlist(archive),
           [{:cwd, String.to_charlist(destination)} | options]
         ) do
      :ok -> :ok
      {:error, reason} -> violation("cannot extract #{archive}: #{inspect(reason)}")
    end
  end

  defp verify_outer!(outer) do
    Enum.each(@outer, fn entry ->
      unless File.regular?(Path.join(outer, entry)) do
        violation("archive is missing #{entry}")
      end
    end)
  end

  defp verify_contents!(unpacked, source_roots) do
    Enum.each(@present, fn entry ->
      unless File.regular?(Path.join(unpacked, entry)) do
        violation("package contents are missing #{entry}")
      end
    end)

    Enum.each(@absent, fn entry ->
      if File.exists?(Path.join(unpacked, entry)) do
        violation("package contains development state #{entry}")
      end
    end)

    Enum.each(all_entries(unpacked), fn path ->
      if File.lstat!(path).type == :symlink do
        violation("package contains symlink #{Path.relative_to(path, unpacked)}")
      end
    end)

    unpacked
    |> regular_files()
    |> Enum.each(fn path ->
      content = File.read!(path)

      if Enum.any?(source_roots, &String.contains?(content, &1)) do
        violation("package leaks a repository path through #{Path.relative_to(path, unpacked)}")
      end
    end)
  end

  defp verify_notice!(unpacked) do
    expected =
      "Wotex Modbus\nCopyright 2026 Wotex contributors\n\n" <>
        "Licensed under the Apache License, Version 2.0.\n"

    unless File.read!(Path.join(unpacked, "NOTICE")) == expected do
      violation("package NOTICE does not identify Wotex Modbus exactly")
    end
  end

  defp verify_metadata!(outer) do
    metadata_path = Path.join(outer, "metadata.config")

    metadata =
      case :file.consult(String.to_charlist(metadata_path)) do
        {:ok, terms} -> Map.new(terms)
        {:error, reason} -> violation("cannot read archive metadata: #{inspect(reason)}")
      end

    expected = %{
      "app" => "wotex_modbus",
      "build_tools" => ["mix"],
      "description" =>
        "Consumer-neutral Modbus protocol values, operations and Web of Things Form mapping",
      "elixir" => "~> 1.18",
      "licenses" => ["Apache-2.0"],
      "name" => "wotex_modbus",
      "version" => @version
    }

    Enum.each(expected, fn {key, value} ->
      unless decode_metadata(Map.get(metadata, key)) == value do
        violation("archive metadata does not declare exact #{key}")
      end
    end)

    links =
      metadata
      |> Map.fetch!("links")
      |> Enum.map(fn {name, url} -> {decode_metadata(name), decode_metadata(url)} end)
      |> Map.new()

    unless links == %{
             "Changelog" =>
               "https://github.com/wotex-project/wotex/blob/main/packages/wotex-modbus/CHANGELOG.md",
             "GitHub" => "https://github.com/wotex-project/wotex",
             "Specifications" =>
               "https://github.com/wotex-project/wotex/tree/main/docs/packages/wotex-modbus"
           } do
      violation("archive metadata does not declare the reviewed public links")
    end

    requirements =
      metadata
      |> Map.fetch!("requirements")
      |> Enum.map(fn requirement ->
        requirement = Map.new(requirement)

        {
          decode_metadata(Map.fetch!(requirement, "name")),
          decode_metadata(Map.fetch!(requirement, "requirement")),
          decode_metadata(Map.fetch!(requirement, "repository")),
          Map.fetch!(requirement, "optional")
        }
      end)
      |> Enum.sort()

    unless requirements == [
             {"jason", "~> 1.4", "hexpm", false},
             {"telemetry", "~> 1.3", "hexpm", false},
             {"wotex", "~> 0.1.0", "hexpm", false},
             {"wotex_runtime", "~> 0.1.0", "hexpm", false}
           ] do
      violation("archive metadata does not declare the reviewed runtime requirements")
    end
  end

  defp decode_metadata(value) when is_binary(value), do: value
  defp decode_metadata(values) when is_list(values), do: Enum.map(values, &decode_metadata/1)

  # `mix run` prunes the code path to the project's applications.
  defp write_private_key!(path) do
    Mix.ensure_application!(:public_key)
    private_key = :public_key.generate_key({:rsa, 2048, 65_537})
    entry = :public_key.pem_entry_encode(:RSAPrivateKey, private_key)
    File.write!(path, :public_key.pem_encode([entry]))
  end

  defp build_registry!(source_root, repository, private_key) do
    run!(
      "mix",
      [
        "hex.registry",
        "build",
        repository,
        "--name=hexpm",
        "--private-key=#{private_key}"
      ],
      source_root,
      package_environment()
    )
  end

  defp with_registry(repository, work, function) do
    {:ok, _} = Application.ensure_all_started(:inets)

    options = [
      port: 0,
      server_name: ~c"localhost",
      server_root: String.to_charlist(work),
      document_root: String.to_charlist(repository),
      bind_address: {127, 0, 0, 1}
    ]

    case :inets.start(:httpd, options) do
      {:ok, service} ->
        try do
          port = Keyword.fetch!(:httpd.info(service), :port)
          function.("http://127.0.0.1:#{port}")
        after
          :ok = :inets.stop(:httpd, service)
        end

      {:error, reason} ->
        violation("cannot start isolated package registry: #{inspect(reason)}")
    end
  end

  defp write_consumer!(consumer) do
    File.mkdir_p!(consumer)

    File.write!(
      Path.join(consumer, "mix.exs"),
      """
      defmodule WotexModbusArchiveConsumer.MixProject do
        use Mix.Project

        def project do
          [
            app: :wotex_modbus_archive_consumer,
            version: "0.0.0",
            elixir: "~> 1.18",
            deps: [{:wotex_modbus, "== #{@version}"}]
          ]
        end

        def application, do: [extra_applications: []]
      end
      """
    )

    for source <-
          ~w(register_codec_fixture.ex register_process_fixture.ex register_process_driver.ex archive_owner.exs
              register_transcript.ex archive_exchange.exs) do
      File.cp!(Path.join("test/support", source), Path.join(consumer, source))
    end

    File.write!(Path.join(consumer, "verify.exs"), @consumer_verification)
  end

  defp exercise_consumer!(consumer, repository_url, repository, inputs, roots, optional) do
    hex_home = Path.join(consumer, ".hex")
    mix_home = Path.join(consumer, ".mix")
    File.mkdir_p!(hex_home)
    File.mkdir_p!(Path.join(mix_home, "archives"))

    environment = consumer_environment(consumer, hex_home, mix_home, roots)

    run!(
      "mix",
      [
        "hex.repo",
        "set",
        "hexpm",
        "--url",
        repository_url,
        "--public-key",
        Path.join(repository, "public_key"),
        "--no-oauth-exchange"
      ],
      consumer,
      environment
    )

    run!("mix", ["deps.get"], consumer, environment)
    verify_installed_archives!(hex_home, inputs)
    verify_hex_lock!(consumer, Map.fetch!(roots, :wotex_modbus))
    run!("mix", ["deps.get", "--check-locked"], consumer, environment)
    ArchiveInputs.installed!(consumer, inputs)
    run!("mix", ["compile", "--warnings-as-errors"], consumer, environment)
    run!("mix", ["run", "--no-start", "--no-compile", "verify.exs"], consumer, environment)

    if optional do
      ArchiveInputs.installed!(consumer, inputs)
      before = digest(Path.join(consumer, "mix.lock"))
      installed_register!(consumer, inputs, environment, optional)
      ^before = digest(Path.join(consumer, "mix.lock"))
    end

    ArchiveInputs.installed!(consumer, inputs)
    verify_installed_archives!(hex_home, inputs)
    digest(Path.join(consumer, "mix.lock"))
  end

  defp installed_register!(consumer, inputs, environment, {pin, bytes}) do
    File.write!(Path.join(consumer, "approval.json"), bytes, [:binary, :exclusive])
    File.cp!("test/interop/register/deployment.exs", Path.join(consumer, "deployment.exs"))

    for source <- ~w(approval.exs admission.exs driver.exs measure.exs verify.exs workload.json) do
      dest = if source == "verify.exs", do: "verify_linux.exs", else: source
      File.cp!(Path.join("test/interop/installed_register", source), Path.join(consumer, dest))
    end

    pins = for app <- ~w(wotex wotex_runtime wotex_modbus), do: Map.fetch!(inputs[app], "sha256")

    run!(
      "mix",
      ["run", "--no-start", "--no-compile", "verify_linux.exs", pin | pins],
      consumer,
      environment
    )
  end

  defp consumer_environment(consumer, hex_home, mix_home, roots) do
    [
      {"ERL_LIBS", ""},
      {"HEX_HOME", hex_home},
      {"HEX_NO_UPDATE_CHECK", "1"},
      {"MIX_BUILD_PATH", Path.join(consumer, "_build")},
      {"MIX_DEPS_PATH", Path.join(consumer, "deps")},
      {"MIX_ENV", "prod"},
      {"MIX_HOME", mix_home},
      {"MIX_ARCHIVES", Path.join(mix_home, "archives")},
      {"MIX_PATH", hex_code_path!()},
      {"WOTEX_ARCHIVE_CONSUMER_ROOT", consumer},
      {"WOTEX_CORE_SOURCE_ROOT", Map.fetch!(roots, :wotex)},
      {"WOTEX_RUNTIME_SOURCE_ROOT", Map.fetch!(roots, :wotex_runtime)},
      {"WOTEX_SOURCE_ROOT", Map.fetch!(roots, :wotex_modbus)},
      {"WOTEX_PATH_DEPS", nil}
    ]
  end

  defp hex_code_path! do
    case :code.which(Hex) do
      path when is_list(path) -> Path.dirname(List.to_string(path))
      _ -> violation("the archive check requires Hex from the active Mix toolchain")
    end
  end

  defp verify_installed_archives!(hex_home, inputs) do
    Enum.each(@candidate_packages, fn {app, version} ->
      name = "#{app}-#{version}.tar"
      installed = Path.join([hex_home, "packages", "hexpm", name])

      expected = inputs[Atom.to_string(app)]["sha256"]

      unless File.regular?(installed) and digest(installed) == expected,
        do: violation("consumer did not install exact archive #{name}")
    end)
  end

  defp verify_hex_lock!(consumer, source_root) do
    lock = Mix.Dep.Lock.read(Path.join(consumer, "mix.lock"))
    source_lock = Mix.Dep.Lock.read(Path.join(source_root, "mix.lock"))

    expected =
      Map.merge(
        @candidate_packages,
        Map.new(@released_packages, &{&1, locked_hex_version!(source_lock, &1)})
      )

    unless Map.keys(lock) |> Enum.sort() == Map.keys(expected) |> Enum.sort() do
      violation("consumer lock contains an unexpected dependency graph")
    end

    Enum.each(expected, fn {package, version} ->
      case Map.fetch!(lock, package) do
        {:hex, ^package, ^version, _, _, _, "hexpm", _} -> :ok
        _ -> violation("consumer lock does not pin #{package} #{version} through Hex")
      end
    end)
  end

  defp package_environment do
    command_environment([{"MIX_ENV", "prod"}])
  end

  defp command_environment(overrides) do
    %{
      "ERL_LIBS" => "",
      "HEX_NO_UPDATE_CHECK" => "1",
      "MIX_PATH" => "",
      "WOTEX_PATH_DEPS" => nil
    }
    |> Map.merge(Map.new(overrides))
    |> Map.to_list()
  end

  defp all_entries(root),
    do: Path.wildcard(Path.join(root, "**/*"), match_dot: true)

  defp regular_files(root), do: Enum.filter(all_entries(root), &File.regular?/1)

  defp digest(path) do
    path
    |> File.read!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp run!(command, arguments, directory, environment) do
    options = [
      cd: directory,
      env: environment,
      into: IO.stream(),
      stderr_to_stdout: true
    ]

    {_, status} = System.cmd(command, arguments, options)

    unless status == 0 do
      violation("#{command} #{Enum.join(arguments, " ")} failed in #{directory}")
    end
  end

  defp violation(message), do: throw({:violation, message})

  defp report(:ok), do: :ok

  defp report({:violation, message}) do
    IO.write(:stderr, [message, "\n"])
    System.halt(1)
  end
end

Wotex.Modbus.Check.Archive.main()
