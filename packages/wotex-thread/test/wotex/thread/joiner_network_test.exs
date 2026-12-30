defmodule Wotex.Thread.JoinerNetworkTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Thread.JoinerNetwork

  @root Path.expand("../../..", __DIR__)

  test "both software inventories include every frozen case exactly once" do
    vectors = load("test/support/joiner_cases.json")

    assert Enum.sort(Enum.map(vectors, & &1["control"])) ==
             ~w(deadline expire invalid loss remove reopen stop wrong)

    for lane <- ~w(normal sanitized) do
      cases = load("test/software/acceptance.json")["lanes"][lane]["required"]

      names =
        for %{"name" => "test WTH08-" <> _ = name, "module" => "Wotex.Thread.OpenThreadInteropTest"} <-
              cases,
            do: name

      assert Enum.sort(names) == Enum.sort(Enum.map(vectors, &("test " <> &1["name"])))
    end
  end

  test "a shared identity, owner directory, real radio or changed binary fails preflight" do
    root = Path.join(System.tmp_dir!(), "simulated")
    rcp = Path.join(root, "ot-rcp")

    pair =
      for {role, id} <- [leader: 41, joiner: 42], into: %{} do
        {role,
         [
           storage_path: Path.join([root, "stores", Atom.to_string(role)]),
           storage_mode: :create_new,
           interface: "wth#{role}",
           allow_network_creation: role == :leader,
           radio_url: "spinel+hdlc+forkpty://#{rcp}?forkpty-arg=#{id}"
         ]}
      end

    assert :ok = JoinerNetwork.validate(pair, root, rcp)

    for {field, value} <- [
          radio_url: "spinel+hdlc+uart:///dev/ttyUSB0",
          radio_url: pair.leader[:radio_url],
          storage_path: pair.leader[:storage_path],
          interface: pair.leader[:interface],
          allow_network_creation: true,
          storage_mode: :open_existing
        ] do
      invalid = %{pair | joiner: Keyword.put(pair.joiner, field, value)}
      assert {:error, :invalid_pair} = JoinerNetwork.validate(invalid, root, rcp)
    end

    hash = Base.encode16(:crypto.hash(:sha256, File.read!(__ENV__.file)), case: :lower)
    assert :ok = JoinerNetwork.verify(__ENV__.file, hash)

    for pin <- [nil, "", String.duplicate("a", 64)] do
      assert {:error, :unverified_executable} = JoinerNetwork.verify(__ENV__.file, pin)
    end
  end

  @tag :tmp_dir
  test "observer records are bounded and omit credential fields", %{tmp_dir: dir} do
    path = Path.join(dir, "host")
    assert %{} == JoinerNetwork.sample(path)
    value = %{"starts" => 1, "active" => false, "admissions" => 1, "peers" => [1]}
    File.write!(path <> ".json", Jason.encode!(value))
    assert ^value = JoinerNetwork.sample(path)

    for invalid <- [
          Map.put(value, "pskd", nil),
          %{value | "peers" => [65_536]},
          %{value | "starts" => 3},
          %{value | "peers" => List.duplicate(1, 17)}
        ] do
      File.write!(path <> ".json", Jason.encode!(invalid))

      assert_raise RuntimeError, "invalid SDK simulation observation", fn ->
        JoinerNetwork.sample(path)
      end
    end
  end

  defp load(path), do: Jason.decode!(File.read!(Path.join(@root, path)))
end
