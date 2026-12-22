defmodule Wotex.CoAP.Datagram do
  @moduledoc """
  Sends and receives the packets of a CoAP connection.

  The package has this for UDP and DTLS. Implement it if you need something else. The process sends these messages to the
  connection, with the reference that it got:

  | Message | Meaning |
  | --- | --- |
  | `{:wotex_datagram, reference, {:data, ip, port, bytes}}` | A packet |
  | `{:wotex_datagram, reference, :closed}` | Closed |

  It can also send an error with a code of this package. Callbacks must return quickly. Close everything after `close/1`, and
  when the owner ends.
  """

  alias Wotex.CoAP.Error
  @type handle :: %{pid: pid(), generation: reference()}
  @type config :: %{
          host: :inet.ip_address(),
          port: :inet.port_number(),
          generation: reference(),
          options: term()
        }

  @doc "Opens owned resources for the explicit owner within the finite timeout."
  @callback open(config(), pid(), pos_integer()) :: {:ok, handle()} | {:error, Error.t()}
  @doc "Transmits one complete datagram to the configured endpoint."
  @callback send(handle(), binary()) :: :ok | {:error, Error.t()}
  @doc "Arms reception of at most one further datagram."
  @callback set_active_once(handle()) :: :ok | {:error, Error.t()}
  @doc "Releases this generation's resources idempotently."
  @callback close(handle()) :: :ok | {:error, Error.t()}
end
