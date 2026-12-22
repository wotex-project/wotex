defmodule Wotex.Conformance.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @readme Path.expand("../../../README.md", __DIR__)

  # Stands in for the reader's library. It is compiled into the archive only.
  @library """
  defmodule MyLibrary do
    def check(%{"title" => _}), do: :ok
    def check(_), do: {:error, [%{"code" => "schema_violation", "phase" => "schema", "path" => "/title"}]}
  end
  """

  @tag :tmp_dir
  test "the README adapter tests the library inside the archive", %{tmp_dir: directory} do
    [adapter | examples] =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))

    File.write!(Path.join(directory, "adapter.exs"), adapter)
    build_archive(Path.join(directory, "my_library.tar.gz"))

    {_, binding} =
      examples
      |> Enum.join("\n")
      |> String.replace("/absolute/path/to", directory)
      |> Code.eval_string()

    report = binding[:report]
    assert report.summary["pass"] == 2, inspect(report.results)
    assert report.summary["not_run"] == 14
    assert is_binary(binding[:json])
  end

  defp build_archive(path) do
    [{module, beam}] = Code.compile_string(@library)
    :code.purge(module)
    :code.delete(module)

    :ok =
      :erl_tar.create(String.to_charlist(path), [{~c"ebin/#{module}.beam", beam}], [:compressed])
  end
end
