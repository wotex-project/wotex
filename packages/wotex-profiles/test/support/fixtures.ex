defmodule Wotex.Profiles.Test.Fixtures do
  @moduledoc false

  @vectors Path.expand("../../priv/vectors", __DIR__)

  @spec limits() :: map()
  def limits, do: json("limits")
  @spec json(String.t()) :: map()
  def json(name), do: Jason.decode!(bytes(name))
  @spec bytes(String.t()) :: binary()
  def bytes(name), do: File.read!(Path.join(@vectors, name <> ".json"))
  @spec profile() :: map()
  def profile, do: json("industrial-profile")
  @spec definition() :: map()
  def definition, do: json("industrial-definition")
  @spec unit() :: map()
  def unit, do: definition()["unit"]
  @spec encode(term()) :: binary()
  def encode(value), do: Jason.encode!(value)

  @spec closure() :: map()
  def closure,
    do: %{
      "definitions" => [definition()],
      "bindings" => [json("installed-binding")],
      "contracts" => json("installed-contracts")
    }

  @spec report(Wotex.Profiles.Projection.t(), String.t()) :: map()
  def report(projection, id \\ "sample") do
    %{
      "channel_id" => id,
      "profile_sha256" => projection.data["profile_sha256"],
      "binding" => projection.data["binding"],
      "capture_epoch" => projection.data["capture_epoch"],
      "source_ref" => "synthetic-source",
      "source_epoch" => String.duplicate("e", 32),
      "sequence" => nil,
      "source_time" => nil,
      "receipt_time" => %{"epoch" => String.duplicate("f", 32), "monotonic_us" => "1"},
      "continuity" => "baseline",
      "quality" => "usable",
      "quality_reason" => nil,
      "value" => %{"type" => "sint", "value" => "25"}
    }
  end
end
