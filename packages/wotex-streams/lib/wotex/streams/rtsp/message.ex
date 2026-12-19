defmodule Wotex.Streams.RTSP.Message do
  @moduledoc false

  alias Wotex.Streams.Schema

  @external_resource Path.expand("../../../../priv/schemas/rtsp.json", __DIR__)
  @limits JSON.decode!(File.read!(@external_resource))["resource_contract"]
  @max_bytes @limits["max_message_bytes"]
  @max_agent @limits["max_user_agent_bytes"]
  @auth ~w(authorization proxy-authorization www-authenticate proxy-authenticate)
  @allowed ~w(cseq transport session range rtp-info user-agent content-length)

  @doc false
  @spec request(term(), String.t(), String.t()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def request(bytes, method, target) do
    with {:ok, line, fields} <- split(bytes),
         :ok <- request_line(line, method, target),
         {:ok, headers} <- headers(fields),
         :ok <- user_agent(headers) do
      {:ok, Map.delete(headers, "user-agent")}
    end
  end

  @doc false
  @spec response(term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def response(bytes) do
    with {:ok, line, fields} <- split(bytes),
         :ok <- response_line(line) do
      headers(fields)
    end
  end

  # Splitting at the first blank line also rejects concatenated messages.
  defp split(bytes) when is_binary(bytes) and byte_size(bytes) in 1..@max_bytes do
    case :binary.split(bytes, "\r\n\r\n") do
      [head, ""] ->
        [line | fields] = :binary.split(head, "\r\n", [:global])
        {:ok, line, fields}

      _ ->
        error()
    end
  end

  defp split(_), do: Schema.error("invalid_input")

  defp request_line(line, method, target) do
    case :binary.split(line, " ", [:global]) do
      [^method, ^target, "RTSP/1.0"] -> :ok
      [^method, _, "RTSP/1.0"] -> Schema.error("stale_basis")
      [_, _, "RTSP/1.0"] -> error()
      [_, _, "RTSP/" <> _] -> Schema.error("unsupported_profile")
      _ -> error()
    end
  end

  defp response_line("RTSP/1.0 200 OK"), do: :ok

  defp response_line("RTSP/1.0 " <> <<status::binary-size(3), " ", _::binary>>)
       when status in ["401", "403", "407"], do: Schema.error("unauthorized")

  defp response_line("RTSP/1.0 " <> _), do: error()
  defp response_line("RTSP/" <> _), do: Schema.error("unsupported_profile")
  defp response_line(_), do: error()

  defp headers(fields) do
    with {:ok, values} <- collect(fields, %{}) do
      case Map.pop(values, "content-length", "0") do
        {"0", rest} -> {:ok, rest}
        _ -> error()
      end
    end
  end

  defp collect([], values), do: {:ok, values}

  defp collect([line | rest], values) do
    case :binary.split(line, ": ") do
      [key, value] ->
        name = String.downcase(key, :ascii)

        with :ok <- allowed(name, value, values) do
          collect(rest, Map.put(values, name, value))
        end

      _ ->
        error()
    end
  end

  defp allowed(name, _, _) when name in @auth, do: Schema.error("unauthorized")

  defp allowed(name, value, fields) do
    if name in @allowed and not Map.has_key?(fields, name) and
         Regex.match?(~r/\A[!-~][ -~]*\z/, value),
       do: :ok,
       else: error()
  end

  defp user_agent(%{"user-agent" => agent}) when byte_size(agent) > @max_agent, do: error()
  defp user_agent(_), do: :ok

  defp error, do: Schema.error("protocol_error")
end
