defmodule ArchiveHost.Store do
  @moduledoc false

  # Only the standalone consumer VM owns this schema. A job spans four
  # independently persisted rows, so an interrupted commit tests rollback.
  @table :archive_host
  @keys [:owner, :work, :charges, :receipts]

  @spec start!() :: :ok
  def start! do
    directory = store_directory!()
    File.mkdir!(directory)
    :ok = :mnesia.create_schema([node()])
    :ok = :mnesia.start()

    {:atomic, :ok} =
      :mnesia.create_table(@table, attributes: [:key, :value], disc_copies: [node()])

    check_table!()
  end

  @spec recover!() :: :ok
  def recover! do
    true = File.regular?(Path.join(store_directory!(), "schema.DAT"))
    :ok = :mnesia.start()
    check_table!()
  end

  defp store_directory! do
    false = Node.alive?()
    :no = :mnesia.system_info(:is_running)
    root = System.fetch_env!("WOTEX_ROUTINES_CONSUMER_ROOT")

    true =
      Map.take(File.stat!(root), [:inode, :major_device]) ==
        Map.take(File.stat!(File.cwd!()), [:inode, :major_device])

    directory = Path.join(root, "store")
    Application.put_env(:mnesia, :dir, String.to_charlist(directory), persistent: true)
    directory
  end

  defp check_table! do
    :ok = :mnesia.wait_for_tables([@table], 5000)
    :disc_copies = :mnesia.table_info(@table, :storage_type)
    :ok
  end

  @spec reopen!() :: :ok
  def reopen! do
    :stopped = :mnesia.stop()
    recover!()
  end

  @spec stop!() :: :stopped
  def stop!, do: :mnesia.stop()

  @spec initialize!(map()) :: term()
  def initialize!(owner) do
    id = {owner.scope, owner.original}

    :created =
      transaction(fn ->
        [] = :mnesia.read(@table, {id, :owner}, :write)
        write(id, :owner, owner)
        write(id, :work, nil)
        write(id, :charges, %{})
        write(id, :receipts, [])
        :created
      end)

    id
  end

  @spec read(term()) :: map()
  def read(id) do
    {:atomic, state} = :mnesia.sync_transaction(fn -> rows(id, :read) end, [], 10)
    state
  end

  @spec change!(term(), (map() -> map())) :: :ok
  def change!(id, update) do
    transaction(fn ->
      state = rows(id, :write)
      owner = update.(state.owner)
      same_basis = put_in(owner.input["time"], state.owner.input["time"]) === state.owner
      basis_revision = state.owner.basis_revision + if(same_basis, do: 0, else: 1)

      write(id, :owner, %{
        owner
        | revision: state.owner.revision + 1,
          basis_revision: basis_revision
      })
    end)
  end

  @spec compare(term(), map(), map(), atom() | {:before_commit, (-> no_return())}) ::
          :ok | :stale | :rolled_back
  def compare(id, expected, proposed, fault \\ :none) do
    transaction(fn ->
      case rows(id, :write) do
        ^expected ->
          write(id, :owner, proposed.owner)
          write(id, :charges, proposed.charges)
          if fault == :after_charge, do: :mnesia.abort(:injected)
          write(id, :work, proposed.work)
          if fault == :after_work, do: :mnesia.abort(:injected)
          write(id, :receipts, proposed.receipts)
          if fault == :after_receipt, do: :mnesia.abort(:injected)
          before_commit(fault)

        _ ->
          :stale
      end
    end)
  end

  defp before_commit({:before_commit, interrupt}), do: interrupt.()
  defp before_commit(_), do: :ok

  defp rows(id, lock) do
    Map.new(@keys, fn key ->
      [{@table, _, value}] = :mnesia.read(@table, {id, key}, lock)
      {key, value}
    end)
  end

  defp write(id, key, value), do: :mnesia.write({@table, {id, key}, value})

  defp transaction(operation) do
    case :mnesia.sync_transaction(operation, [], 10) do
      {:atomic, result} ->
        :ok = :mnesia.sync_log()
        result

      {:aborted, :injected} ->
        :rolled_back

      {:aborted, reason} ->
        raise "host transaction failed #{inspect(reason)}"
    end
  end
end
