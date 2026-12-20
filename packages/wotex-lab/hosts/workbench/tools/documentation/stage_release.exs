alias WotexLabWorkbench.Documentation.Publication

[source, destination, digest] = System.argv()

case Publication.stage_release(source, destination, digest) do
  :ok -> :ok
  {:error, reason} -> Mix.raise("could not stage release documentation: #{inspect(reason)}")
end
