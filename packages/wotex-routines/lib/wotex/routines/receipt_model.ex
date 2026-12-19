defmodule Wotex.Routines.ReceiptModel do
  @moduledoc false

  @phases ~w(proposed reserved handed completed refused failed unknown cancelled)

  @fresh ["fresh", 0, 0, false, "none", false]
  @proposed ["proposed", 1, 0, false, "none", false]
  @reserved ["reserved", 1, 1, false, "none", false]
  @refused ["refused", 1, 0, false, "none", true]
  @handed ["handed", 1, 1, true, "none", false]
  @handed_acked ["handed", 1, 1, true, "ack", false]
  @completed ["completed", 1, 1, true, "match", true]
  @satisfied ["completed", 1, 0, false, "satisfied", true]
  @satisfied_held ["completed", 1, 1, false, "satisfied", true]
  @failed ["failed", 1, 1, true, "none", true]
  @unknown ["unknown", 1, 1, true, "none", true]
  @cancelled ["cancelled", 1, 0, false, "none", true]
  @cancelled_held ["cancelled", 1, 1, false, "none", true]
  @unknown_acked ["unknown", 1, 1, true, "ack", true]

  # Keep the emitted Maude rules and the checked labels on one finite relation.
  @moves [
    {"manual-first", "manual", @fresh, @proposed},
    {"held", "held", @proposed, @reserved},
    {"refused", "refused", @proposed, @refused},
    {"handoff", "handoff", @reserved, @handed},
    {"ack", "ack", @handed, @handed_acked},
    {"ack-repeat", "ack", @handed_acked, @handed_acked},
    {"match", "match", @handed, @completed},
    {"match-after-ack", "match", @handed_acked, @completed},
    {"failed", "failed", @handed, @failed},
    {"unknown", "unknown", @handed, @unknown},
    {"cancel-proposed", "cancel", @proposed, @cancelled},
    {"cancel-reserved", "cancel", @reserved, @cancelled_held},
    {"cancel-handed", "cancel", @handed, @unknown},
    {"cancel-acked", "cancel", @handed_acked, @unknown_acked}
  ]

  @satisfaction_moves [
    {"satisfied-proposed", "satisfied", @proposed, @satisfied},
    {"satisfied-reserved", "satisfied", @reserved, @satisfied_held},
    {"satisfied-repeat", "satisfied", @satisfied, @satisfied},
    {"satisfied-repeat-held", "satisfied", @satisfied_held, @satisfied_held}
  ]

  @loops Enum.map(@phases, &{"manual-" <> &1, "manual", &1}) ++
           Enum.map(~w(reserved handed), &{"held-repeat-" <> &1, "held", &1}) ++
           [{"handoff-repeat", "handoff", "handed"}] ++
           Enum.map(
             ~w(completed refused failed unknown cancelled),
             &{"cancel-" <> &1, "cancel", &1}
           )

  @doc false
  @spec initial() :: nonempty_list(false | 0 | String.t())
  def initial, do: @fresh

  @doc false
  @spec edge?(list(), term(), term()) :: boolean()
  def edge?([phase | _] = from, event, to) do
    move?(@moves, from, event, to) or
      (from === to and
         Enum.any?(@loops, fn {_, label, source} -> event === label and phase === source end))
  end

  @doc false
  @spec satisfaction_edge?(nonempty_list(), term(), term()) :: boolean()
  def satisfaction_edge?(from, event, to) do
    edge?(from, event, to) or move?(@satisfaction_moves, from, event, to)
  end

  defp move?(moves, from, event, to) do
    Enum.any?(moves, fn {_, label, first, last} ->
      event === label and from === first and to === last
    end)
  end

  @doc false
  @spec bytes(boolean()) :: String.t()
  def bytes(value), do: render(value, "RECEIPT", "none ack match", @moves)

  @doc false
  @spec satisfaction_bytes(boolean()) :: String.t()
  def satisfaction_bytes(value) do
    render(value, "SATISFACTION", "none ack match satisfied", @moves ++ @satisfaction_moves)
  end

  defp render(value, name, evidence, moves) do
    rules =
      Enum.map(moves, fn {label, _, first, last} ->
        {label, Enum.join(first, ", "), Enum.join(last, ", ")}
      end)

    repeats = Enum.map(@loops, fn {label, _, phase} -> identity(label, phase) end)
    literal = if value, do: "true", else: "false"

    """
    mod ROUTINE-#{name}-PREFIX is
      protecting NAT .
      protecting BOOL .
      sorts Phase Evidence State .
      ops fresh proposed reserved handed completed refused failed unknown cancelled : -> Phase [ctor] .
      ops #{evidence} : -> Evidence [ctor] .
      op state : Phase Nat Nat Bool Evidence Bool -> State [ctor] .
      op requested : -> Bool .
      eq requested = #{literal} .
    #{Enum.map_join(rules ++ repeats, "\n", &rule/1)}
    endm
    """
  end

  defp identity(label, phase) do
    state = phase <> ", N:Nat, S:Nat, H:Bool, E:Evidence, Z:Bool"
    {label, state, state}
  end

  defp rule({label, left, right}), do: "  rl [#{label}] : state(#{left}) => state(#{right}) ."
end
