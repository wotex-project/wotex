Code.require_file("../../../bin/support/child_environment.exs", __DIR__)
Code.require_file("../../../bin/support/reference_runner.exs", __DIR__)
Code.require_file("../../../bin/support/reference_services.exs", __DIR__)

defmodule Wotex.Lab.ReferenceServicesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.{ReferenceRunner, ReferenceServices}

  @moduletag :tmp_dir
  @root "WOTEX_LAB_REFERENCE_SERVICES"
  @broker %{"WOTEX_LAB_BROKER" => "1"}
  @database %{"WOTEX_LAB_GREPTIME" => "1"}
  @image "greptime/greptimedb:v1.1.4@sha256:9726587eac95d0360755254cd59a528dbf48abfdf268478aea6a644f62afe44c"
  @id String.duplicate("a", 64)
  @other String.duplicate("b", 64)
  @prefix "label=wotex-lab-reference="

  test "only selected services contribute their pinned image digests" do
    images = ReferenceServices.images()
    assert images.greptime == @image
    assert ["eclipse-mosquitto:2", broker] = String.split(images.broker, "@")
    assert [_, database] = String.split(@image, "@")
    assert broker =~ ~r/\Asha256:[a-f0-9]{64}\z/

    for mqtt <- [false, true], db <- [false, true] do
      lanes = %{broker: mqtt, greptime: db, maude: true}
      fixtures = ReferenceServices.fixtures(lanes)
      assert Map.get(fixtures, "broker-image") == if(mqtt, do: broker)
      assert Map.get(fixtures, "greptime-image") == if(db, do: database)
      assert map_size(fixtures) == Enum.count([mqtt, db], & &1)
    end
  end

  test "disabled lanes discard any inherited owner without invoking Docker", %{tmp_dir: work} do
    inherited = %{@root => "/unrelated", "WOTEX_LAB_BROKER" => "0"}
    docker = fn _ -> flunk("unexpected cleanup") end
    env = ReferenceServices.run!(work, inherited, docker, & &1)
    assert Map.fetch!(env, @root) == nil
    assert File.ls!(work) == []
  end

  test "each selected suite has a private directory and a distinct label", %{tmp_dir: work} do
    roots =
      for env <- [@broker, @database, Map.merge(@broker, @database)] do
        result =
          ReferenceServices.run!(work, env, &empty/1, fn scoped ->
            root = scoped[@root]
            assert Map.delete(scoped, @root) == env
            assert Path.dirname(root) == Path.expand(work)
            assert Bitwise.band(File.stat!(root).mode, 0o777) == 0o700
            File.write!(Path.join(root, "fixture"), "")
            {:ok, root}
          end)

        assert {:ok, root} = result
        assert_received {:checked, owner}
        assert owner == Path.basename(root)
        assert owner =~ ~r/\Aservices-[a-f0-9]{32}\z/
        refute File.exists?(root)
        root
      end

    assert length(Enum.uniq(roots)) == 3
  end

  test "nonzero exits, timeouts and exceptions all check for survivors", %{tmp_dir: work} do
    for result <- [%{status: 7, outcome: "exit"}, %{status: 124, outcome: "timeout"}] do
      assert ^result = ReferenceServices.run!(work, @broker, &empty/1, fn _ -> result end)
      assert_received {:checked, _}
    end

    assert_raise RuntimeError, "interrupted", fn ->
      ReferenceServices.run!(work, @broker, &empty/1, fn _ -> raise "interrupted" end)
    end

    assert_received {:checked, _}
    assert File.ls!(work) == []
  end

  test "an absent runner or missing receipt cannot bypass cleanup", %{tmp_dir: work} do
    command = "/usr/bin/true"

    for {runner, error} <- [
          {Path.join(work, "absent"), ~r/could not start/},
          {command, ~r/invalid_runner_receipt/}
        ] do
      assert_raise RuntimeError, error, fn ->
        ReferenceServices.run!(work, @broker, &empty/1, fn _ ->
          ReferenceRunner.run!(%{executable: runner}, work, command, [],
            deadline_ms: 500,
            temp_dir: work
          )
        end)
      end

      assert_received {:checked, _}
      assert File.ls!(work) == []
    end
  end

  test "malformed, ambiguous or oversized lists never reach inspection", %{tmp_dir: work} do
    too_many = Enum.map_join(1..33, "\n", &String.pad_leading(to_string(&1), 64, "0"))

    for ids <- ["\n", @id <> "\n\n", @id <> "\n" <> @id, "aaa", String.upcase(@id), too_many] do
      assert_raise RuntimeError, ~r/invalid reference fixture inventory/, fn ->
        ReferenceServices.run!(work, @database, fn ["ps" | _] -> ids end, & &1)
      end
    end

    assert File.ls!(work) == []
  end

  test "an incomplete or changed ownership record prevents every removal", %{tmp_dir: work} do
    for mismatch <- [
          fn _ -> "" end,
          fn row -> row <> "\n" <> row end,
          &String.replace(&1, @other, @id),
          &String.replace(&1, "services-", "other-"),
          &String.replace(&1, @image, "greptime/greptimedb:v1.1.4"),
          &String.replace(&1, @image, "other")
        ] do
      assert_raise RuntimeError, ~r/fixture ownership mismatch/, fn ->
        run_database(work, @database, mismatch)
      end
    end

    assert_raise RuntimeError, ~r/fixture ownership mismatch/, fn ->
      run_database(work, @broker, & &1)
    end

    refute_received :removed
    assert File.ls!(work) == []
  end

  test "recovery still fails the suite, including if removal was ineffective", %{tmp_dir: work} do
    for {remaining, error} <- [{"", ~r/was removed/}, {@other, ~r/survived removal/}] do
      assert_raise RuntimeError, error, fn ->
        run_database(work, @database, & &1, remaining)
      end

      assert_received :removed
      assert_received :rechecked
      assert File.ls!(work) == []
    end
  end

  test "a failed cleanup command fails the check and discards private files", %{tmp_dir: work} do
    assert_raise RuntimeError, "connection lost", fn ->
      ReferenceServices.run!(work, @broker, fn ["ps" | _] -> raise "connection lost" end, fn env ->
        File.write!(Path.join(env[@root], "configuration"), "")
      end)
    end

    assert File.ls!(work) == []
  end

  defp empty(["ps", "--all", "--quiet", "--no-trunc", "--filter", @prefix <> owner]) do
    send(self(), {:checked, owner})
    ""
  end

  defp run_database(work, env, change, remaining \\ "") do
    token = make_ref()

    docker = fn
      ["ps", "--all", "--quiet", "--no-trunc", "--filter", @prefix <> owner] ->
        receive do
          {:recheck, ^token, ^owner} ->
            send(self(), :rechecked)
            remaining
        after
          0 ->
            send(self(), {:owner, owner})
            @id <> "\n" <> @other <> "\n"
        end

      ["inspect", "--type", "container", "--format", _, @id, @other] ->
        assert_received {:owner, owner}
        send(self(), {:recheck, token, owner})
        "#{@id} #{owner} #{@image}\n" <> change.("#{@other} #{owner} #{@image}")

      ["rm", "--force", "--volumes", @id, @other] ->
        send(self(), :removed)
        ""
    end

    ReferenceServices.run!(work, env, docker, & &1)
  end
end
