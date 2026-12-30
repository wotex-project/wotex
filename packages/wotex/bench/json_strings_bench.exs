alias Wotex.{Error, JSON}

cases = %{
  "256 KiB plain text" => :binary.copy("reading ", 32_768),
  "128 KiB UTF-8" => :binary.copy("💡", 32_768),
  "16 KiB alternating with escapes" => :binary.copy("v\n", 8_192)
}

inputs =
  Map.new(cases, fn {name, text} ->
    {:ok, json} = JSON.encode(text)
    size = byte_size(json) - 2
    {name, %{json: json, limit: size, text: text}}
  end)

Benchee.run(
  %{
    "accept at lexical byte limit" => fn %{json: json, limit: limit, text: text} ->
      {:ok, ^text} = JSON.decode(json, max_string_bytes: limit)
    end,
    "refuse one source byte over limit" => fn %{json: json, limit: limit} ->
      {:error, %Error{code: :string_limit_exceeded, phase: :parse}} =
        JSON.decode(json, max_string_bytes: limit - 1)
    end
  },
  inputs: inputs,
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/json_strings.md",
     title: "# JSON source string limits",
     description: """
     Each input holds one string. The byte limit includes escape spelling
     and excludes the opening and closing quotation marks. Accepted cases
     include decoding. Refusal occurs in the preflight scan.
     """}
  ]
)
