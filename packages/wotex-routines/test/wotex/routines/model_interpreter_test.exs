Code.require_file("../../../bin/model_interpreter.exs", __DIR__)

defmodule Wotex.Routines.ModelInterpreterTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.Check.ModelInterpreter

  setup do
    dir =
      Path.join(
        System.tmp_dir!(),
        "model-input-" <> Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
      )

    File.mkdir!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    path = Path.join(dir, "maude")
    bytes = :binary.copy("interpreter fixture", 4_000)
    File.write!(path, bytes)
    File.chmod!(path, 0o700)

    %{
      dir: dir,
      path: path,
      pin: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower),
      options: [model_consumer: true, maude_path: path]
    }
  end

  test "selection is explicit and measures the executable without launching it", c do
    assert {:ok, nil} = ModelInterpreter.select([])
    assert {:ok, measured} = ModelInterpreter.select(c.options)
    assert measured == %{path: c.path, sha256: c.pin, pinned: false}
    assert {:ok, pinned} = ModelInterpreter.select([{:maude_sha256, c.pin} | c.options])
    assert pinned == %{measured | pinned: true}
  end

  test "wrong pins and changed bytes never fall back to unpinned execution", c do
    for bad <- [String.upcase(c.pin), :binary.copy("0", 64), "sha256:" <> c.pin, "", "bad"] do
      assert {:error, "interpreter SHA-256 mismatch"} =
               ModelInterpreter.select([{:maude_sha256, bad} | c.options])
    end

    File.write!(c.path, "changed", [:append])

    assert {:error, "interpreter SHA-256 mismatch"} =
             ModelInterpreter.select([{:maude_sha256, c.pin} | c.options])
  end

  test "missing, ambiguous and nonexecutable inputs are refused", c do
    for options <- [
          [model_consumer: true],
          [maude_path: c.path],
          [maude_sha256: c.pin],
          [model_consumer: true, maude_sha256: c.pin],
          [model_consumer: true, maude_path: "maude"],
          [model_consumer: true, maude_path: Path.join(c.dir, "absent")],
          [model_consumer: true, maude_path: c.dir],
          [{:maude_path, c.path} | c.options],
          c.options ++ [maude_sha256: c.pin, maude_sha256: c.pin]
        ] do
      assert {:error, _} = ModelInterpreter.select(options)
    end

    File.chmod!(c.path, 0o600)
    assert {:error, _} = ModelInterpreter.select(c.options)
    File.chmod!(c.path, 0o700)
    File.write!(c.path, "")
    assert {:error, _} = ModelInterpreter.select(c.options)
  end
end
