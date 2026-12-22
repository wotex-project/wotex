defmodule Wotex.Zigbee.Bench.Custody do
  @moduledoc false

  alias Wotex.Zigbee.{DataRequest, Downlinks, Event, Freshness, Routes}
  alias Wotex.Zigbee.Freshness.Policy

  @report <<8, 7, 10, 0::little-16, 0x21, 42::little-16>>

  @spec ieee(pos_integer()) :: binary()
  def ieee(index), do: <<index::64>>

  @spec routes(reference(), pos_integer()) :: Routes.t()
  def routes(epoch, count) do
    {:ok, table} = Routes.new(epoch, count)

    entries =
      for index <- 1..count, into: %{} do
        {ieee(index),
         %{
           peer_ieee: ieee(index),
           route_address: index,
           owner_epoch: epoch,
           owner_sequence: 1,
           generation: index,
           observed_at_ms: 0,
           expires_at_ms: 86_400_000,
           status: :current,
           last_conflict: nil
         }}
      end

    table = %{table | generation: count, entries: entries}
    true = Routes.valid?(table)
    table
  end

  @spec request(pos_integer(), binary()) :: DataRequest.t()
  def request(index, correlation) do
    {:ok, request} =
      DataRequest.new(
        peer_ieee: ieee(index),
        route_address: index,
        destination_endpoint: 2,
        source_endpoint: 1,
        cluster: 6,
        transaction: 7,
        correlation_id: correlation,
        data: <<1, 7, 0>>
      )

    request
  end

  # Spreads the entries over as few peers as the per-peer bound permits.
  @spec downlinks(reference(), pos_integer()) :: Downlinks.t()
  def downlinks(epoch, count) do
    {:ok, queue} = Downlinks.new(epoch, capacity: count, per_peer: 128, max_bytes: 131_072)

    entries =
      for ticket <- 1..count do
        %{
          ticket: ticket,
          request: request(div(ticket - 1, 128) + 1, "bench-#{ticket}"),
          enqueued_at_ms: 0,
          expires_at_ms: 1_000
        }
      end

    queue = %{queue | entries: entries, generation: count, last_now_ms: 0}
    true = Downlinks.valid?(queue)
    queue
  end

  # Every stream retains one observed report so later calls revalidate evidence.
  @spec freshness(reference(), pos_integer()) :: Freshness.t()
  def freshness(epoch, count) do
    {:ok, table} = Freshness.new(epoch, count)

    entries =
      for index <- 1..count, into: %{} do
        {:ok, policy} =
          Policy.report(
            peer_ieee: ieee(index),
            remote_endpoint: 2,
            local_endpoint: 1,
            cluster: 0x0402,
            attribute_id: 0,
            type: 0x21,
            expected_interval_ms: 60_000,
            grace_ms: 1_000
          )

        event = report(epoch, index, index, 1)

        receipt = %{
          peer_ieee: ieee(index),
          event: event,
          disposition: :value,
          records: [%{id: 0, type: 0x21, status: :success, value: 42, raw: <<42, 0>>}]
        }

        {Policy.key(policy),
         %{policy: policy, armed_at_ms: 0, latest: receipt, eligible: receipt, previous: nil}}
      end

    table = %{
      table
      | entries: entries,
        last_now_ms: 1,
        last_owner_sequence: count,
        last_received_at_ms: 1
    }

    true = Freshness.valid?(table)
    table
  end

  @spec report(reference(), pos_integer(), pos_integer(), integer()) :: Event.t()
  def report(epoch, index, sequence, received_at) do
    %Event{
      kind: :af_incoming,
      subsystem: 4,
      id: 0x81,
      payload: @report,
      endpoint: 1,
      transaction: 7,
      source_address: index,
      source_endpoint: 2,
      cluster: 0x0402,
      link_quality: 90,
      security_used: true,
      owner_epoch: epoch,
      owner_sequence: sequence,
      received_at_ms: received_at
    }
  end
end
