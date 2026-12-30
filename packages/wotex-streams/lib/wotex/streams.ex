defmodule Wotex.Streams do
  @moduledoc """
  Receives data streams with fixed limits on memory and time.

  | Task | Module |
  | --- | --- |
  | Run a stream | `Wotex.Streams.Session` |
  | Receive a loopback RTSP camera | `Wotex.Streams.LiveCamera` |
  | Read recorded RTP packets | `Wotex.Streams.RTP` |
  | Read a WebRTC data channel | `Wotex.Streams.WebRTC` |
  | Read a Sendspin player stream | `Wotex.Streams.Sendspin` |
  | Check a recorded RTSP conversation | `Wotex.Streams.RTSP` |
  | Add another source | `Wotex.Streams.Binding` |
  | Check limits, descriptions and frames | `Wotex.Streams.Limits`, `Wotex.Streams.Descriptor`, `Wotex.Streams.Frame` |

  Values are maps with string keys, and large numbers are decimal strings, so they survive
  JSON unchanged. This module has the shared result types.

  Only an authorized live camera open connects. An accepted frame was received. That
  does not mean that anyone saw or heard it.
  """

  @version Mix.Project.config()[:version]

  @typedoc "An error, with a code and the path to the wrong field."
  @type error :: %{optional(<<_::32>>) => String.t() | [String.t() | non_neg_integer()]}

  @doc "The package version."
  @spec version() :: String.t()
  def version, do: @version
end
