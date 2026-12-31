defmodule WotexLabWorkbench.Test.ChildEnvironment do
  @moduledoc false

  # Environment for the Docker children of the explicit Workbench lanes. It
  # keeps the contributor's toolchain environment (paths, locale, Docker home)
  # but clears every variable whose name carries a credential by convention,
  # so a token in the shell that runs the suite never reaches docker.

  @credential ~r/TOKEN|SECRET|PASSWORD|PASSWD|API_KEY|CREDENTIAL/

  # Only the extracted reference runner supplies a per-suite owner.
  @doc false
  @spec docker_run() :: [String.t()]
  def docker_run do
    case System.get_env("WOTEX_LAB_REFERENCE_SERVICES") do
      nil -> ["run"]
      root -> ["run", "--label", "wotex-lab-reference=" <> Path.basename(root)]
    end
  end

  @doc false
  @spec scrubbed() :: [{String.t(), nil}]
  def scrubbed do
    for {name, _} <- System.get_env(), Regex.match?(@credential, name), do: {name, nil}
  end
end
