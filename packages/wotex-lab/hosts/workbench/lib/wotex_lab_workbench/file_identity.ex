defmodule WotexLabWorkbench.FileIdentity do
  @moduledoc false

  @fields [:type, :size, :inode, :major_device, :minor_device, :mode, :mtime, :ctime]

  @doc false
  # Compares two `lstat` results taken around a read. A difference means the file
  # was replaced or changed meanwhile, so its contents must not be trusted.
  @spec unchanged?(File.Stat.t(), File.Stat.t()) :: boolean()
  def unchanged?(before, later), do: Map.take(before, @fields) == Map.take(later, @fields)
end
