defmodule WotexLabWorkbench.FileIdentityTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias WotexLabWorkbench.FileIdentity

  @tag :tmp_dir
  test "a rewritten or replaced file is noticed", %{tmp_dir: directory} do
    path = Path.join(directory, "secret")
    File.write!(path, "one")
    original = File.lstat!(path)
    assert FileIdentity.unchanged?(original, File.lstat!(path))

    File.write!(path, "three")
    refute FileIdentity.unchanged?(original, File.lstat!(path))

    replacement = Path.join(directory, "replacement")
    File.write!(replacement, "one")
    File.rename!(replacement, path)
    refute FileIdentity.unchanged?(original, File.lstat!(path))
  end

  test "each compared attribute matters, and the access time does not" do
    stat = %File.Stat{
      type: :regular,
      size: 1,
      inode: 2,
      major_device: 3,
      minor_device: 4,
      mode: 0o100600,
      mtime: 5,
      ctime: 6,
      atime: 7
    }

    for change <- [
          type: :symlink,
          size: 0,
          inode: 0,
          major_device: 0,
          minor_device: 0,
          mode: 0o100644,
          mtime: 0,
          ctime: 0
        ] do
      refute FileIdentity.unchanged?(stat, struct!(stat, [change])), inspect(change)
    end

    assert FileIdentity.unchanged?(stat, %{stat | atime: 0})
  end
end
