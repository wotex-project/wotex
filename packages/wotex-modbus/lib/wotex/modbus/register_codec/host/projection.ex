defmodule Wotex.Modbus.RegisterCodec.Host.Projection do
  @moduledoc false

  # Wire has already checked the generic value grammar. A successful
  # register reply must also have a unique inverse under this Plan.
  @derive {Inspect, only: []}
  @type t :: %__MODULE__{packed: binary() | nil}
  defstruct [:packed]

  @doc false
  @spec capture(binary(), map(), map()) :: t()
  def capture(input, %{"format" => "packed-bcd-v1"} = metadata, %{"registers" => width})
      when map_size(metadata) == 1 and byte_size(input) == 2 * width and width in 1..4,
      do: %__MODULE__{packed: :binary.copy(input)}

  def capture(_, _, _), do: %__MODULE__{}

  @doc false
  @spec matches?(t(), map(), map()) :: boolean()
  def matches?(
        %__MODULE__{packed: bytes},
        %{"type" => "decimal", "coefficient" => coefficient, "exponent" => exponent},
        config
      )
      when is_binary(bytes) do
    {digits, sign} = signed(coefficient, config["signed"])
    width = 4 * config["registers"] - byte_size(sign)
    zeros = if coefficient == "0", do: 0, else: exponent - config["scale"]
    padding = width - byte_size(digits) - zeros

    # Check before multiplication or padding. An admitted exponent can
    # differ from the scale by 65,535 even for a single register.
    if padding >= 0 and zeros >= 0 do
      encoded = String.duplicate("0", padding) <> digits <> String.duplicate("0", zeros) <> sign
      encoded == ordered_hex(bytes, config)
    else
      false
    end
  end

  def matches?(_, _, _), do: false

  defp signed("-" <> digits, true), do: {digits, "D"}
  defp signed(digits, true), do: {digits, "C"}
  defp signed(digits, false), do: {digits, ""}

  defp ordered_hex(bytes, config) do
    words =
      for <<a, b <- bytes>>,
        do: if(config["byte_order"] == "little", do: <<b, a>>, else: <<a, b>>)

    words = if config["word_order"] == "little", do: Enum.reverse(words), else: words
    :binary.encode_hex(IO.iodata_to_binary(words))
  end
end
