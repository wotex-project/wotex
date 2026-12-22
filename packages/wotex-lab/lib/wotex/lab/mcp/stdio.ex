defmodule Wotex.Lab.MCP.Stdio do
  @moduledoc """
  Offers the MCP server to a program that starts it, such as an editor.

  `run/3` reads one message from each line and writes the answer as one line. A line that is too long (1 MiB, or
  `:max_line_bytes`) or not JSON gets an error, and the next line is read. It stops at the end of the input. Other output goes
  to standard error.

  `main/1` starts it without a Lab, unless you give one, and without writing.
  """

  alias Wotex.Lab.MCP.Server

  @max_line_bytes 1_048_576

  @doc "Runs the loop over the given devices; returns the final session state."
  @spec run(Server.t(), IO.device(), IO.device(), keyword()) :: Server.t()
  def run(state, input, output, opts \\ []) do
    max_line = Keyword.get(opts, :max_line_bytes, @max_line_bytes)

    case IO.binread(input, :line) do
      :eof ->
        state

      {:error, _} ->
        state

      line when is_binary(line) ->
        state = step(state, line, output, max_line)
        run(state, input, output, opts)
    end
  end

  @doc "Handles one raw line."
  @spec step(Server.t(), binary(), IO.device(), pos_integer()) :: Server.t()
  def step(state, line, output, max_line) do
    trimmed = String.trim_trailing(line, "\n")

    cond do
      trimmed == "" ->
        state

      byte_size(trimmed) > max_line ->
        write(output, parse_error("line exceeds #{max_line} bytes"))
        state

      true ->
        dispatch(state, trimmed, output, max_line)
    end
  end

  defp dispatch(state, trimmed, output, max_line) do
    case Wotex.JSON.decode(trimmed, max_bytes: max_line) do
      {:ok, message} ->
        {reply, state} = Server.handle(state, message)
        if reply, do: write(output, reply)
        state

      {:error, _} ->
        write(output, parse_error("line is not a JSON object"))
        state
    end
  end

  @doc "Process entry: a read-only session over standard input and output."
  @spec main([String.t()]) :: :ok
  def main(_) do
    {:ok, state} = Server.new()
    run(state, :stdio, :stdio)
    :ok
  end

  defp write(output, reply) do
    {:ok, json} = Wotex.JSON.encode(reply)
    IO.binwrite(output, json <> "\n")
  end

  defp parse_error(message),
    do: %{"jsonrpc" => "2.0", "id" => nil, "error" => %{"code" => -32_700, "message" => message}}
end
