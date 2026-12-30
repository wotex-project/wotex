defmodule Wotex.BLE.Software.Run do
  @moduledoc """
  Runs the Bluetooth tests in a virtual machine.

  This is for `mix wotex.software.run`. For each version of Elixir and Erlang, it starts a new virtual machine with two
  virtual Bluetooth adapters, BlueZ and a test device. A run may take ten minutes.

  It passes only if exactly the expected number of tests ran and all passed, and nothing is still running at the end.
  `result.json` has the results. No real radio is used, so distance and interference are not tested.
  """

  alias Wotex.BLE.Software.{Build, Fixture, Operations, WriteTrace}

  @lanes ~w(latest lower)
  @evidence ~w(console.log runtime.log exunit.log exunit.json stress.jsonl peer.log
    public-peer-result.json guest-result.json btvirt.log dbus.log bluetoothd.log btmon.log)

  @doc "Reads the arguments of the task."
  @spec arguments(term()) :: {:ok, String.t()} | {:error, :invalid_native_build_arguments}
  defdelegate arguments(args), to: Build

  @doc "Runs the tests with both versions of Elixir and returns the folder with the results."
  @spec run(String.t()) :: {:ok, map()} | {:error, term()}
  def run(workspace), do: run(workspace, File.cwd!(), Operations)

  @doc false
  @spec run(term(), term(), module()) :: {:ok, map()} | {:error, term()}
  def run(workspace, root, operations)
      when is_binary(workspace) and is_binary(root) and is_atom(operations) do
    with {:ok, manifest} <- Build.verified(workspace, root, operations),
         {:ok, expected} <-
           Fixture.public_case_count(Path.join(workspace, "context/public/source/wotex-ble")),
         {:ok, directory} <- run_directory(workspace) do
      context = %{
        workspace: workspace,
        tools: manifest["identity"]["tools"],
        image: manifest["images"]["public"]["id"],
        directory: directory,
        expected: expected
      }

      lanes = Enum.map(@lanes, &lane(context, operations, &1))
      finish(context, manifest, lanes, operations)
    end
  end

  def run(_, _, _), do: {:error, :invalid_build_workspace}

  @doc false
  @spec evaluate(String.t(), pos_integer()) :: {:ok, map()} | {:error, term()}
  def evaluate(directory, expected) do
    with {:ok, guest} <- json(directory, "guest-result.json"),
         true <-
           guest == %{
             "result" => 0,
             "owned_processes_remaining" => 0,
             "virtual_controllers_remaining" => 0
           } || {:error, {:guest_failed, guest}},
         {:ok, console} <- File.read(Path.join(directory, "console.log")),
         false <- String.contains?(console, "Kernel panic") && {:error, :kernel_panic},
         {:ok, peer} <- json(directory, "public-peer-result.json"),
         true <- peer["clean"] == true || {:error, :peer_not_released},
         {:ok, report} <- json(directory, "exunit.json"),
         true <-
           report["counts"] == %{"passed" => expected} || {:error, {:exunit, report["counts"]}},
         true <- passed?(report["cases"], expected) || {:error, :exunit_cases},
         {:ok, trace} <- WriteTrace.read(directory) do
      {:ok,
       %{
         "exunit" => report["counts"],
         "peer" => peer["statistics"],
         "writes" => trace.counts,
         "wire_sha256" => trace.digest
       }}
    else
      {:error, _} = error -> error
      _ -> {:error, :invalid_lane_evidence}
    end
  end

  defp passed?(cases, expected)
       when is_list(cases) and expected > 0 and length(cases) == expected do
    names =
      for %{"module" => module, "name" => name, "status" => "passed"} <- cases,
          is_binary(module) and module != "" and is_binary(name) and name != "",
          into: MapSet.new(),
          do: {module, name}

    MapSet.size(names) == expected
  end

  defp passed?(_, _), do: false

  defp run_directory(workspace) do
    directory =
      Path.join([
        workspace,
        "runs",
        "run-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
      ])

    with :ok <- File.mkdir_p(Path.dirname(directory)),
         :ok <- File.mkdir(directory) do
      {:ok, directory}
    else
      _ -> {:error, :software_run_filesystem}
    end
  end

  defp lane(context, operations, lane) do
    directory = Path.join(context.directory, lane)
    guest = "wotex-ble-software-guest-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
    names = [guest, guest <> "-disk"]
    lane_context = Map.put(context, :logs, directory)
    started = System.monotonic_time(:millisecond)

    outcome =
      with :ok <- File.mkdir(directory),
           :ok <- File.write(Path.join(directory, "lane"), lane),
           {:ok, _} <- disk(lane_context, operations, guest, lane),
           {:ok, _} <- boot(lane_context, operations, guest, lane) do
        evaluate(directory, context.expected)
      end

    remaining = cleanup(lane_context, operations, names)
    File.rm(Path.join(directory, "disk.qcow2"))
    elapsed = System.monotonic_time(:millisecond) - started

    record = %{
      "lane" => lane,
      "elapsed_ms" => elapsed,
      "containers_remaining" => remaining,
      "evidence" => evidence(directory, operations)
    }

    case outcome do
      {:ok, observed} when remaining == 0 ->
        {digest, facts} = Map.pop!(observed, "wire_sha256")

        record
        |> put_in(["evidence", "wire.btsnoop"], digest)
        |> Map.merge(facts)
        |> Map.put("status", "passed")

      {:ok, _} ->
        Map.put(record, "status", "failed") |> Map.put("reason", "container_cleanup")

      {:error, reason} ->
        Map.merge(record, %{"status" => "failed", "reason" => inspect(reason)})
    end
  end

  defp disk(context, operations, guest, lane) do
    relative = Path.relative_to(Path.join(context.directory, lane), context.workspace)

    args = [
      "run",
      "--rm",
      "--name",
      guest <> "-disk",
      "--network",
      "none",
      "--mount",
      mount(context),
      context.image,
      "qemu-img",
      "create",
      "-f",
      "qcow2",
      "-F",
      "raw",
      "-b",
      "/work/rootfs.raw",
      "/work/#{relative}/disk.qcow2"
    ]

    Build.docker(context, operations, :disk, args, 60_000)
  end

  defp boot(context, operations, guest, lane) do
    relative = Path.relative_to(Path.join(context.directory, lane), context.workspace)

    Build.docker(
      context,
      operations,
      :console,
      [
        "run",
        "--rm",
        "--name",
        guest,
        "--network",
        "none",
        "--mount",
        mount(context),
        context.image
      ] ++
        ~w(qemu-system-aarch64 -M virt-7.2 -cpu cortex-a57 -accel tcg -smp 4 -m 2048 -nographic -no-reboot -nic none) ++
        ["-kernel", "/boot/vmlinuz-6.1.0-59-arm64", "-initrd", "/boot/initrd.img-6.1.0-59-arm64"] ++
        ["-append", "console=ttyAMA0 root=/dev/vda rw noresume init=/bootstrap.sh"] ++
        ["-drive", "file=/work/#{relative}/disk.qcow2,format=qcow2,if=virtio"] ++
        ["-fsdev", "local,id=fixture,path=/work/#{relative},security_model=none"] ++
        ["-device", "virtio-9p-pci,fsdev=fixture,mount_tag=fixture"],
      600_000
    )
  end

  defp mount(context), do: "type=bind,src=#{context.workspace},target=/work"

  defp cleanup(context, operations, names) do
    Enum.count(names, fn name ->
      filter = ["ps", "-aq", "--filter", "name=^/#{name}$"]

      case Build.docker(context, operations, :cleanup_list, filter, 60_000) do
        {:ok, present} ->
          if String.trim(present) != "",
            do: Build.docker(context, operations, :cleanup_remove, ["rm", "-f", name], 60_000)

          remaining?(Build.docker(context, operations, :cleanup_verify, filter, 60_000))

        _ ->
          true
      end
    end)
  end

  defp remaining?({:ok, output}), do: String.trim(output) != ""
  defp remaining?(_), do: true

  defp evidence(directory, operations) do
    for name <- @evidence,
        path = Path.join(directory, name),
        match?({:ok, %File.Stat{type: :regular}}, File.lstat(path)),
        {:ok, digest} <- [operations.digest(path)],
        into: %{},
        do: {name, digest}
  end

  defp json(directory, name) do
    with {:ok, bytes} <- File.read(Path.join(directory, name)),
         {:ok, value} when is_map(value) <- Jason.decode(bytes) do
      {:ok, value}
    else
      _ -> {:error, {:missing_lane_evidence, name}}
    end
  end

  defp finish(context, manifest, lanes, operations) do
    {:ok, build} = operations.digest(Path.join(context.workspace, "software-manifest.json"))

    result = %{
      "schema" => "wotex.ble.software-run",
      "version" => 1,
      "build_manifest_sha256" => build,
      "native_host_sha256" =>
        Enum.find_value(
          manifest["native"]["binaries"],
          &(&1["purpose"] == "sdk_host" && &1["sha256"])
        ),
      "expected_cases" => context.expected,
      "lanes" => lanes,
      "result" => if(Enum.all?(lanes, &(&1["status"] == "passed")), do: "passed", else: "failed")
    }

    File.write!(Path.join(context.directory, "result.json"), Jason.encode!(result) <> "\n")

    if result["result"] == "passed",
      do: {:ok, Map.put(result, "directory", context.directory)},
      else: {:error, {:software_run_failed, context.directory}}
  end
end
