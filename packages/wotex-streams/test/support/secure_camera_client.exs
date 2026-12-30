defmodule Wotex.Streams.SecureCameraClient do
  @moduledoc false

  alias Wotex.Streams.{SecureCamera, Session}

  @sample JSON.decode!(File.read!(Application.app_dir(:wotex_streams, "priv/vectors/session.json")))
  @clock @sample["frame"]["received_at"]["clock_epoch"]
  @pin SecureCamera.registration()
  @limits Map.merge(@sample["limits"], %{
            "max_frame_bytes" => 1488,
            "max_pending_events" => 16,
            "max_stream_queue_bytes" => 23_808,
            "max_total_queue_bytes" => 23_808,
            "startup_ms" => 5000,
            "control_ms" => 2000,
            "cleanup_ms" => 1000,
            "guard_poll_ms" => 1000,
            "guard_ttl_ms" => 3000
          })
  @track hd(@sample["descriptor"]["tracks"])
         |> put_in(["clock", "rate_n"], 90_000)
         |> Map.merge(%{
           "role" => hd(@pin["roles"]),
           "format_ref" => hd(@pin["format_contracts"]),
           "maximum_frame_bytes" => 1488
         })
  @descriptor Map.merge(@sample["descriptor"], %{
                "profile" => @pin["profile"],
                "direction" => "receive",
                "tracks" => [@track]
              })

  @spec descriptor() :: map()
  def descriptor, do: @descriptor

  @spec limits() :: map()
  def limits, do: @limits

  @spec configuration(map(), pid()) :: map()
  def configuration(route, producer) do
    {:ok, config} = SecureCamera.install(@pin, @descriptor, @limits, route)
    basis = SecureCamera.basis(@descriptor, route)
    started = System.monotonic_time(:microsecond)

    stream =
      Map.merge(hd(@sample["status"]["streams"]), %{
        "format_ref" => @track["format_ref"],
        "source_clock" => @track["clock"],
        "stream_epoch" => new_epoch("00")
      })

    status =
      Map.merge(@sample["status"], %{
        "profile" => @pin["profile"],
        "streams" => [stream],
        "session_epoch" => new_epoch("00")
      })

    Map.merge(config, %{
      owner: self(),
      receiver: self(),
      producer: producer,
      restart: :temporary,
      descriptor: @descriptor,
      limits: @limits,
      initial_status: status,
      basis: basis,
      lease_ms: 15_000,
      clock: fn -> {@clock, System.monotonic_time(:microsecond) - started} end,
      clock_epoch: @clock,
      guard: fn _ -> {:ok, basis, 20_000_000} end,
      next_epochs: fn [<<prefix::binary-size(30), "00">>] -> [prefix <> "01"] end
    })
  end

  @spec control({pid(), binary()}, pos_integer(), String.t()) :: term()
  def control({pid, epoch}, n, op) do
    Session.control(
      pid,
      Map.merge(@sample["control"], %{
        "operation" => op,
        "expected_session_epoch" => epoch,
        "request_id" => "camera-#{n}",
        "request_sequence" => to_string(n),
        "deadline_us" => "15000000"
      })
    )
  end

  defp new_epoch(suffix), do: Base.encode16(:crypto.strong_rand_bytes(15), case: :lower) <> suffix
end
