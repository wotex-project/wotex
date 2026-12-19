defmodule Wotex.Routines.AnalysisProfile do
  @moduledoc false

  alias Wotex.Routines.{DelayModel, Error, ParallelModel}

  @proposal %{
    module: "ROUTINE-PROPOSAL-PREFIX",
    initial: "state(fresh, 0)",
    depth: 2,
    solutions: 4,
    transitions: 5,
    states: MapSet.new(["state(fresh,0)", "state(proposed,1)", "state(cancelled,1)"])
  }
  @condition %{
    module: "ROUTINE-CONDITION-PREFIX",
    initial: "state(fresh, 0, none)",
    depth: 2,
    solutions: 9,
    transitions: 44,
    states:
      MapSet.new([
        "state(fresh,0,none)",
        "state(blocked,0,unknown)",
        "state(blocked,0,unmet)",
        "state(blocked,1,unknown)",
        "state(blocked,1,unmet)",
        "state(proposed,1,met)",
        "state(cancelled,0,none)",
        "state(cancelled,1,none)"
      ])
  }
  @receipt %{
    module: "ROUTINE-RECEIPT-PREFIX",
    initial: "state(fresh, 0, 0, false, none, false)",
    depth: 5,
    solutions: 13,
    transitions: 37,
    states:
      MapSet.new([
        "state(fresh,0,0,false,none,false)",
        "state(proposed,1,0,false,none,false)",
        "state(reserved,1,1,false,none,false)",
        "state(handed,1,1,true,none,false)",
        "state(handed,1,1,true,ack,false)",
        "state(completed,1,1,true,match,true)",
        "state(refused,1,0,false,none,true)",
        "state(failed,1,1,true,none,true)",
        "state(unknown,1,1,true,none,true)",
        "state(unknown,1,1,true,ack,true)",
        "state(cancelled,1,0,false,none,true)",
        "state(cancelled,1,1,false,none,true)"
      ])
  }

  @satisfaction %{
    @receipt
    | module: "ROUTINE-SATISFACTION-PREFIX",
      solutions: 15,
      transitions: 45,
      states:
        MapSet.union(
          @receipt.states,
          MapSet.new([
            "state(completed,1,0,false,satisfied,true)",
            "state(completed,1,1,false,satisfied,true)"
          ])
        )
  }

  @doc false
  @spec select(map()) :: {:ok, map()} | {:error, Error.t()}
  def select(%{"scope" => %{"profile" => "proposal-prefix@1"}}), do: {:ok, @proposal}
  def select(%{"scope" => %{"profile" => "condition-prefix@1"}}), do: {:ok, @condition}
  def select(%{"scope" => %{"profile" => "receipt-prefix@1"}}), do: {:ok, @receipt}

  def select(%{"scope" => %{"profile" => "satisfaction-prefix@1"}}), do: {:ok, @satisfaction}

  def select(%{"scope" => %{"profile" => "parallel-pending@1"}, "program" => %{"ir" => ir}}),
    do: {:ok, ParallelModel.profile(ir)}

  def select(%{"scope" => %{"profile" => "delay-prefix@1"}, "program" => %{"ir" => ir}}) do
    delay = hd(ir["steps"]["steps"])["duration_ms"]
    {:ok, DelayModel.profile(delay, ir["run_ms"])}
  end

  def select(_), do: Error.refusal(:unsupported_analysis_scope)
end
