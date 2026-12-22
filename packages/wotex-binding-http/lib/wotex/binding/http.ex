defmodule Wotex.Binding.HTTP do
  @moduledoc """
  Connects Wotex Runtime to Things over HTTP and Server-Sent Events.

  You provide the HTTP client as a `Wotex.Binding.HTTP.Client`. This package decides which
  request to send and what the response means.

  | Call | To get |
  | --- | --- |
  | `profile/0` | What the binding supports, for the Runtime profile list |
  | `config/1` | A checked configuration with your client, headers and size limits |
  | `transport/1` | The entry for the Runtime transport map, under `:http` |
  | `empty_body/0` | An Action input that sends no body; `nil` sends JSON `null` |

  Passwords and tokens are passed to your client separately for each request, and never
  appear in requests, results or errors. Loading the package starts nothing.
  """

  alias Wotex.Binding.HTTP.{Config, EmptyBody, Error, Transport}
  alias Wotex.Runtime.BindingProfile

  @operations ~w(readproperty writeproperty observeproperty unobserveproperty invokeaction queryaction cancelaction subscribeevent unsubscribeevent)a

  @doc "Builds the HTTP binding profile used by Wotex Runtime Form selection."
  @spec profile() :: {:ok, BindingProfile.t()} | {:error, Wotex.Runtime.Error.t()}
  def profile do
    BindingProfile.new(
      id: :http,
      schemes: ["http", "https"],
      operations: @operations,
      media_types: ["application/json"]
    )
  end

  @doc "Builds validated configuration for a consumer-supplied client."
  @spec config(keyword()) :: {:ok, Config.t()} | {:error, Error.t()}
  def config(opts), do: Config.new(opts)

  @doc "Returns the Runtime transport tuple for validated configuration."
  @spec transport(Config.t()) :: {module(), Config.t()}
  def transport(%Config{} = config), do: {Transport, config}

  @doc "Returns an explicit marker for an operation with no HTTP request body."
  @spec empty_body() :: EmptyBody.t()
  def empty_body, do: EmptyBody.new()
end
