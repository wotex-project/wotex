defmodule ArchiveHost.Recovery do
  @moduledoc false

  alias ArchiveHost.{Inputs, Store, Transaction}
  alias DecisionArchiveInputs, as: Input

  # Each writer runs only in its own disposable, non-distributed consumer VM.
  # The expected states below do not come from the transaction under test.
  @actor "worker:one"
  @points [
    {"waiting", :reserve, :committed, :waiting, false},
    {"reserve", :reserve, :committed, :held, false},
    {"claim", :claim, :committed, :claimed, false},
    {"marked", :handoff, :committed, :marked, false},
    {"sent", :handoff, :sent, :marked, true},
    {"settled", :settle, :committed, :settled, true},
    {"before-reserve", :reserve, :before_commit, nil, false},
    {"before-claim", :claim, :before_commit, :held, false},
    {"before-handoff", :handoff, :before_commit, :claimed, false},
    {"before-settle", :settle, :before_commit, :marked, true}
  ]

  @spec run([String.t()]) :: :ok | no_return()
  def run(args) do
    root = Path.join(File.cwd!(), "_build/test/lib/wotex_routines/ebin")

    for module <- [Wotex.Routines.Temporal, Wotex.Routines.Decision, Wotex.Routines.Driver] do
      Code.ensure_loaded!(module)
      ^root = Path.dirname(to_string(:code.which(module)))
    end

    passive!()
    :ok = Store.recover!()
    perform(args)
    :stopped = Store.stop!()
    :no = :mnesia.system_info(:is_running)
    passive!()
    :ok
  end

  defp passive! do
    running = Enum.map(Application.started_applications(), &elem(&1, 0))

    for app <- [:wotex, :wotex_continuum, :wotex_routines] do
      true = Application.load(app) in [:ok, {:error, {:already_loaded, app}}]
      true = Application.spec(app, :mod) in [nil, []]
      false = app in running
    end
  end

  defp perform(["interrupt", name]) do
    {^name, stage, point, _, _} = List.keyfind(@points, name, 0)
    id = Store.initialize!(owner(name))
    if stage in [:claim, :handoff, :settle], do: :held = advance(id, :reserve)
    if stage in [:handoff, :settle], do: :claimed = advance(id, :claim)

    if stage == :settle do
      :marked = advance(id, :handoff)
      observe_send!(id, name)
    end

    before = Store.read(id)

    opts =
      if point == :before_commit do
        [abort: {:before_commit, fn -> interrupt!(name, before) end}]
      else
        [
          hook: fn
            ^stage, ^point ->
              if point == :sent, do: observe_send!(id, name)
              interrupt!(name, Store.read(id))

            _, _ ->
              :ok
          end
        ]
      end

    Transaction.advance(id, stage, @actor, self(), opts)
    raise "host did not stop at #{name}"
  end

  defp perform([phase]) when phase in ["recover", "verify"] do
    checked =
      for {name, _, _, status, sent?} <- @points do
        owner = owner(name)
        id = {owner.scope, owner.original}
        cut = Store.read(id)
        ^sent? = File.regular?("sent-" <> name)
        if sent?, do: match_digest!("sent-" <> name, {id, @actor, cut.work.step})

        if phase == "recover" do
          match_digest!("interrupted-" <> name, cut)
          ^status = state(cut)
          expected_charge!(cut, status)
          reconcile(id, status)
          final = Store.read(id)
          true = final.charges === cut.charges
          write_digest!("recovered-" <> name, final)
        end

        final = Store.read(id)
        match_digest!("recovered-" <> name, final)
        expected = terminal(status)
        ^expected = state(final)
        if expected == :settled, do: "completed" = Transaction.run(final)["status"]
        if expected == :unknown, do: "unknown" = Transaction.run(final)["status"]
        "archive:restarted" = final.owner.input["time"]["epoch"]
        :recovered = advance(id, :reserve)
        :out_of_order = advance(id, :claim)
        :out_of_order = advance(id, :handoff)
        :out_of_order = advance(id, :settle)
        ^final = Store.read(id)
        no_send!()
        Mix.shell().info("host #{phase} #{name} -> #{expected}, send observed #{sent?}")
      end

    count = length(checked)
    10 = count
    File.write!("host-" <> phase <> "-count", Integer.to_string(count), [:exclusive])
  end

  defp owner(name) do
    index = Enum.find_index(@points, &(elem(&1, 0) == name))
    steps = if name == "waiting", do: Input.delay(2), else: Input.effect()
    Inputs.owner(1_000_000_000 + index, steps)
  end

  defp state(%{work: nil}), do: nil
  defp state(cut), do: cut.work.status

  defp terminal(nil), do: :blocked
  defp terminal(:marked), do: :unknown
  defp terminal(:settled), do: :settled
  defp terminal(_), do: :cancelled

  defp advance(id, stage), do: Transaction.advance(id, stage, @actor, self())

  defp expected_charge!(cut, status) when status in [nil, :waiting] do
    0 = map_size(cut.charges)
    [] = cut.receipts
  end

  defp expected_charge!(cut, _) do
    step = cut.work.step
    true = cut.charges === %{step => "charge:one"}
    [%{"ref" => "charge:one", "original" => ^step}] = Transaction.run(cut)["spent"]
  end

  defp reconcile(id, status) do
    # Classify an uncertain historical handoff on its recorded coordinates.
    # No new claim may use the previous boot's elapsed clock.
    if status == :marked do
      :out_of_order = advance(id, :handoff)
      :unknown = advance(id, :unknown)
      "unknown" = Transaction.run(Store.read(id))["status"]
    end

    :ok = Store.change!(id, &put_in(&1.input["time"]["epoch"], "archive:restarted"))

    case status do
      nil -> :blocked = advance(id, :reserve)
      :waiting -> :cancelled = advance(id, :reserve)
      :held -> :cancelled = advance(id, :claim)
      :claimed -> :cancelled = advance(id, :handoff)
      _ -> :recovered = advance(id, :reserve)
    end
  end

  defp observe_send!(id, name) do
    receive do
      {:simulated_send, ^id, @actor, step} -> write_digest!("sent-" <> name, {id, @actor, step})
    after
      0 -> raise "missing simulated send"
    end
  end

  defp no_send! do
    receive do
      {:simulated_send, _, _, _} -> raise "unexpected simulated send"
    after
      0 -> :ok
    end
  end

  defp interrupt!(name, expected) do
    no_send!()
    passive!()
    write_digest!("interrupted-" <> name, expected)
    # No Mnesia stop, application shutdown or VM exit handlers may flush
    # state after this boundary. Only the child Mix process reaches it.
    :erlang.halt(78, flush: false)
  end

  defp write_digest!(file, data), do: File.write!(file, digest(data), [:exclusive, :sync])

  defp match_digest!(file, data) do
    digest = digest(data)
    ^digest = File.read!(file)
  end

  defp digest(data), do: :crypto.hash(:sha256, :erlang.term_to_binary(data, [:deterministic]))
end
