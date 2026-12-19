defmodule Wotex.Routines.ParallelModel do
  @moduledoc false

  alias Wotex.Routines.Error

  @initial ["fresh", 0, 0, "none"]
  @outcomes ~w(left-unknown right-refused left-suppressed right-suppressed)
  @left ~w(joint right-refused right-suppressed)
  @right ~w(joint left-unknown left-suppressed)

  @doc false
  @spec compile(map()) :: {:ok, binary()} | {:error, Error.t()}
  def compile(program) do
    ir = program["ir"]
    source = program["source"]
    context = program["context"]

    with true <- source["parameters"] == %{} and context["definitions"] == [],
         true <- program["profile"]["pending_work"] >= 2,
         true <- ir["trigger"] == %{"kind" => "manual"} and ir["condition"] == [["literal", true]],
         [name] <- source["bindings"],
         true <- map_size(context["bindings"]) == 1 and output?(context, name),
         %{"kind" => "parallel", "branches" => [a, b]} <- ir["steps"],
         true <- effect?(a, name) and effect?(b, name) do
      {:ok, bytes(a["input"], b["input"])}
    else
      _ -> Error.refusal(:unsupported_model_scope, "/program")
    end
  end

  defp output?(context, name) do
    reference = context["bindings"][name]["basis"]

    Enum.any?(context["bases"], fn basis ->
      Map.take(basis, ~w(id version semantic_digest)) == reference and
        basis["affordance"]["operation"] == "writeproperty" and
        basis["value"]["type"] == "boolean"
    end)
  end

  defp effect?(node, name) do
    node["kind"] == "effect" and node["binding"] == name and
      node["completion"] == "reported_match" and is_boolean(node["input"])
  end

  # Declare the expected state set independently of emitted rule coverage.
  @doc false
  @spec profile(map()) :: map()
  def profile(ir) do
    [left, right] = ir["steps"]["branches"]
    equal = left["input"] == right["input"]

    live =
      for a <- 0..1,
          b <- 0..1,
          result <- [normal(equal) | @outcomes],
          do: "state(live,#{a},#{b},#{result})"

    stopped = for a <- 0..1, b <- 0..1, do: "state(cancelled,#{a},#{b},none)"

    %{
      module: "ROUTINE-PARALLEL-PENDING",
      initial: "state(fresh, 0, 0, none)",
      depth: 6,
      solutions: 26,
      transitions: if(equal, do: 217, else: 209),
      states: MapSet.new(["state(fresh,0,0,none)" | live ++ stopped])
    }
  end

  @doc false
  @spec relation(map()) :: MapSet.t()
  def relation(ir) do
    [a, b] = ir["steps"]["branches"]
    MapSet.new(transitions(a["input"] == b["input"]))
  end

  defp bytes(left, right) do
    """
    mod ROUTINE-PARALLEL-PENDING is
      protecting NAT .
      protecting BOOL .
      sorts State Phase Decision Inputs .
      ops fresh live cancelled : -> Phase [ctor] .
      ops none joint clash left-unknown right-refused left-suppressed right-suppressed : -> Decision [ctor] .
      op state : Phase Nat Nat Decision -> State [ctor] .
      op pair : Bool Bool -> Inputs [ctor] .
      op requested : -> Inputs .
      eq requested = pair(#{left}, #{right}) .
    #{Enum.map_join(transitions(left == right), "\n", &rule/1)}
    endm
    """
  end

  defp normal(true), do: "joint"
  defp normal(false), do: "clash"

  defp transitions(equal) do
    default = normal(equal)
    first = {"manual", @initial, ["live", 0, 0, default]}

    live =
      for a <- 0..1,
          b <- 0..1,
          result <- [default | @outcomes],
          edge <- cuts(["live", a, b, result], default),
          do: edge

    stopped =
      for a <- 0..1, b <- 0..1, event <- ~w(manual resume cancel) do
        final = ["cancelled", a, b, "none"]
        {event, final, final}
      end

    [first | live ++ stopped]
  end

  defp cuts([_, a, b, result] = from, normal) do
    both = ["live", a, b, normal]
    left = ["live", a, b, "right-suppressed"]
    right = ["live", a, b, "left-suppressed"]

    [
      {"manual", from, both},
      {"resume", from, both},
      {"unknown-left", from, ["live", a, b, "left-unknown"]},
      {"refuse-right", from, ["live", a, b, "right-refused"]},
      {"suppress-left", from, right},
      {"suppress-right", from, left},
      {"prefer-left", from, if(normal == "joint", do: both, else: left)},
      {"prefer-right", from, if(normal == "joint", do: both, else: right)},
      {"cancel", from, ["cancelled", a, b, "none"]}
    ] ++
      held(result in @left, "hold-left", from, ["live", 1, b, normal]) ++
      held(result in @right, "hold-right", from, ["live", a, 1, normal])
  end

  defp held(true, name, from, to), do: [{name, from, to}]
  defp held(false, _, _, _), do: []

  defp rule({label, from, to}),
    do: "  rl [#{label}] : state(#{Enum.join(from, ",")}) => state(#{Enum.join(to, ",")}) ."
end
