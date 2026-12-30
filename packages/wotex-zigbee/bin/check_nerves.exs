for source <- ~w(archive_members qualification/contract nerves/target nerves/build nerves/guest) do
  Code.require_file(source <> ".exs", __DIR__)
end

defmodule Wotex.Zigbee.Check.Nerves do
  @moduledoc false

  alias Wotex.Zigbee.Check.ArchiveMembers, as: Members
  alias Wotex.Zigbee.Check.Nerves.{Build, Guest, Target}
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @spec run([String.t()]) :: :ok
  def run(["--target", name, "--workspace", root, "--archive", path, "--sha256", pin]) do
    target = Target.fetch!(name)
    archive = Members.pinned!(path, pin)
    files = Members.verify!(archive)
    source = revision!()
    Target.create!(root)
    build = Build.prepare!(name, target, root, files)
    measured = Build.measure!(build, files)

    suites =
      for {suite, count} <- [{"serial_pty", 19}, {"disk_continuity", 13}], into: %{} do
        result = Guest.run!(build, suite, count, measured["driver_sha256"])
        ^measured = Build.measure!(build, files)
        ^archive = Members.pinned!(path, pin)
        ^files = Members.verify!(archive)
        Mix.shell().info("#{name} #{suite} passed=#{count}")
        {suite, result}
      end

    ^source = revision!()

    report = %{
      "source_revision" => source,
      "source_path" => "packages/wotex-zigbee",
      "nerves" => "1.15.0",
      "erts" => "17.0.6",
      "circuits_uart" => "1.7.0",
      "target" => name,
      "archive_sha256" => pin,
      "system" => "2.1.2",
      "toolchain" => "15.3.1",
      "architecture" => target.architecture,
      "beam_sha256" => target.beam,
      "loader_sha256" => target.loader_pin,
      "libc_sha256" => target.libc,
      "elixir" => System.version(),
      "guest" => Guest.image(),
      "installation" => measured,
      "suites" => suites,
      "physical_acceptance" => "not_assessed"
    }

    C.write!(Path.join(root, "guest.json"), C.encode(report))
    Mix.shell().info("Zigbee target software passed. Physical acceptance remains unassessed.")
  end

  def run(_) do
    Mix.raise("expected --target NAME --workspace NEW --archive ABSOLUTE_PATH --sha256 DIGEST")
  end

  defp revision! do
    {changes, 0} = System.cmd("git", ~w(status --porcelain -- .))

    if changes == "" do
      {revision, 0} = System.cmd("git", ~w(rev-parse HEAD))
      String.trim(revision)
    else
      "development"
    end
  end
end

Wotex.Zigbee.Check.Nerves.run(System.argv())
