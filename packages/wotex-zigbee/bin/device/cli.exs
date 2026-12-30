defmodule Wotex.Zigbee.Check.Device.CLI do
  @moduledoc false

  alias Wotex.Zigbee.Check.Device.{Plan, Review}
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @spec command([binary()]) :: {0 | 1 | 2, map()}
  def command(arguments) do
    dispatch(arguments)
  rescue
    _ -> {2, %{"error" => "invalid command, plan or pin"}}
  end

  defp dispatch(["plan", input, output]) do
    workspace!([input, output])
    value = input |> C.read!() |> C.decode() |> Plan.build!() |> C.encode()
    C.write!(output, value)
    {0, %{"plan_sha256" => C.digest(value)}}
  end

  defp dispatch(["next", plan, pin, directory]) do
    workspace!([plan, directory])
    context = Plan.load!(plan, pin)

    examine(fn ->
      result = Review.read!(context, directory)
      {if(result.valid, do: 0, else: 1), Review.next(context, result)}
    end)
  end

  defp dispatch(["seal", plan, pin, directory, output]) do
    workspace!([plan, directory, output])
    context = Plan.load!(plan, pin)

    case examine(fn -> Review.read!(context, directory) end) do
      %{valid: true, index: index} ->
        bytes = C.encode(index)
        C.write!(output, bytes)
        {0, %{"index_sha256" => C.digest(bytes)}}

      _ ->
        invalid()
    end
  end

  defp dispatch(["review", plan, pin, directory, index, index_pin]) do
    workspace!([plan, directory, index])
    context = Plan.load!(plan, pin)
    bytes = C.read!(index)
    ^index_pin = C.digest(bytes)

    examine(fn ->
      expected = C.decode(bytes)
      ^bytes = C.encode(expected)
      result = Review.read!(context, directory, expected)
      {if(result.complete, do: 0, else: 1), Review.report(result)}
    end)
  end

  defp dispatch(_), do: raise(ArgumentError)

  defp workspace!([first | _] = paths) do
    parent = Path.dirname(first)
    C.private!(parent)
    ^paths = Enum.uniq(paths)
    true = Enum.all?(paths, &(Path.expand(&1) == &1 and Path.dirname(&1) == parent))
  end

  defp examine(operation) do
    operation.()
  rescue
    _ -> invalid()
  end

  defp invalid do
    {1, %{"error" => "invalid evidence", "physical_acceptance" => "not_assessed"}}
  end
end
