defmodule Wotex.Streams.RegistrationTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{Registration, RTP, Status}

  @sample JSON.decode!(File.read!("priv/vectors/session.json"))
  @limits @sample["limits"]
  @descriptor @sample["descriptor"]
  @track hd(@descriptor["tracks"])
  @format @track["format_ref"]
  @other %{@format | "id" => "urn:example:signed"}
  @contracts ~w(implementation_ref parameter_schema security_contract timing_contract resource_contract lifecycle_contract vector_ref)
  @pin Map.new(@contracts, fn name ->
         ref = %{
           "id" => "urn:example:" <> name,
           "version" => "1.2.3",
           "sha256" => :crypto.hash(:sha256, name) |> Base.encode16(case: :lower)
         }

         {name, ref}
       end)
       |> Map.merge(%{
         "profile" => @descriptor["profile"],
         "directions" => ~w(duplex send),
         "roles" => ["urn:example:sensor", @track["role"]],
         "operations" => ~w(close open start status),
         "format_contracts" => [@format, @other]
       })

  test "only the closed registration is admitted, even when both inputs are the same" do
    assert {:ok, @pin} = Registration.new(@pin, @limits)
    assert {:ok, _} = Registration.new(RTP.registration(), @limits)

    for key <- Map.keys(@pin) do
      invalid(Map.delete(@pin, key))
      invalid(Map.put(@pin, key, nil))
    end

    for value <- [
          nil,
          [@pin],
          %URI{},
          Map.put(@pin, "endpoint", "private"),
          Map.put(@pin, :__struct__, URI),
          Map.put(@pin, "open", fn -> flunk() end)
        ] do
      invalid(value)
    end

    for key <- ["profile" | @contracts] do
      invalid(put_in(@pin, [key, "sha256"], String.duplicate("F", 64)))
      invalid(put_in(@pin, [key, "version"], "1.02.3"))
      invalid(put_in(@pin, [key, "id"], "relative"))
      invalid(put_in(@pin, [key, "other"], "private"))
    end

    for key <- ~w(roles directions operations format_contracts) do
      values = @pin[key]

      for bad <- [[], Enum.reverse(values), [hd(values) | values], [hd(values) | 3]] do
        invalid(Map.put(@pin, key, bad))
      end
    end

    invalid(%{@pin | "directions" => ["output"]})
    invalid(%{@pin | "roles" => ["not a URI"]})
    invalid(%{@pin | "operations" => ["grant"]})
    invalid(%{@pin | "format_contracts" => [@other["id"]]})
    invalid(%{@pin | "roles" => [<<255>>]})
    invalid(%{@pin | "roles" => ["urn:role" <> <<0>>]})
  end

  test "the registration has its own exact byte, node, URI and depth bounds" do
    role = "urn:" <> String.duplicate("s", 252)
    value = %{@pin | "roles" => [role]}
    # One registration, eight references of four nodes, four arrays and
    # their one role, two directions, four operations and two format references.
    nodes = 1 + 8 * 4 + 4 + 1 + 2 + 4 + 2 * 4
    bytes = byte_size(JSON.encode!(value))
    limits = %{@limits | "max_control_bytes" => bytes, "max_nodes" => nodes, "max_depth" => 4}
    assert {:ok, ^value} = Registration.new(value, limits)

    for key <- ~w(max_control_bytes max_nodes max_depth) do
      assert {:error, %{"code" => "invalid_input", "path" => []}} =
               Registration.new(value, Map.update!(limits, key, &(&1 - 1)))
    end

    invalid(%{value | "roles" => [role <> "x"]})
    invalid(%{value | "roles" => List.duplicate(role, 3_000)})

    assert {:error, %{"code" => "invalid_input"}} =
             Registration.check(@pin, @pin, @descriptor, "open", %{})
  end

  test "the pin covers every contract and never discovers an alternative" do
    assert :ok = check(@descriptor)

    for key <- @contracts ++ ~w(roles directions operations format_contracts) do
      assert {:error, %{"code" => "stale_basis", "path" => []}} =
               Registration.check(@pin, Map.delete(@pin, key), @descriptor, "open", @limits)
    end

    for key <- ["profile" | @contracts] do
      changed = put_in(@pin, [key, "version"], "2.0.0")

      assert {:error, %{"code" => "stale_basis"}} =
               Registration.check(@pin, changed, @descriptor, "open", @limits)
    end

    for missing <- [nil, %{}, RTP.registration(), [@pin, @pin]] do
      assert {:error, %{"code" => "unsupported_profile"}} =
               Registration.check(@pin, missing, @descriptor, "open", @limits)
    end

    assert {:error, %{"code" => "invalid_input"}} = check(Map.delete(@descriptor, "tracks"))

    assert {:error, %{"code" => "unsupported_profile"}} =
             check(put_in(@descriptor, ["profile", "id"], "urn:example:other"))

    assert {:error, %{"code" => "stale_basis"}} =
             check(put_in(@descriptor, ["profile", "sha256"], String.duplicate("d", 64)))
  end

  test "required contracts and every track are checked before the operation" do
    later = %{@track | "id" => String.duplicate("f", 32), "format_ref" => @other}
    d = %{@descriptor | "tracks" => [@track, later]}
    refs = Enum.map(@contracts, &@pin[&1]) ++ [@format, @other]
    requirements = Enum.sort_by(refs, & &1["id"])

    for operation <- @pin["operations"] do
      assert :ok = check(%{d | "requires" => requirements}, operation)
    end

    assert {:error, %{"code" => "unsupported_profile"}} = check(%{d | "direction" => "receive"})

    for ref <- refs do
      drifted = %{ref | "version" => "9.0.0"}
      assert {:error, %{"code" => "unsupported_profile"}} = check(%{d | "requires" => [drifted]})
    end

    for bad <- [
          %{later | "role" => "urn:example:other"},
          put_in(later, ["format_ref", "version"], "2.0.0")
        ] do
      assert {:error, %{"code" => "unsupported_format"}} =
               check(%{d | "tracks" => [@track, bad]}, "pause")
    end

    for op <- ["pause", "renew", nil, :open, %URI{}] do
      assert {:error, %{"code" => "unsupported_operation"}} = check(d, op)
    end
  end

  test "registration fields do not extend the delivery status error path vocabulary" do
    error = %{"code" => "invalid_input", "path" => ["implementation_ref"]}
    status = %{@sample["status"] | "error" => error}
    assert {:error, %{"code" => "invalid_input"}} = Status.new(status, @descriptor, @limits)
  end

  defp invalid(value) do
    assert {:error, %{"code" => "invalid_input", "path" => []}} = Registration.new(value, @limits)
    assert {:error, _} = Registration.check(value, value, @descriptor, "open", @limits)
  end

  defp check(d, op \\ "open"), do: Registration.check(@pin, @pin, d, op, @limits)
end
