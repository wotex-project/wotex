defmodule Wotex.ProfilesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  test "reports the package version" do
    assert Wotex.Profiles.version() == "0.1.0"
  end

  test "the application declares the OTP library used for profile identities" do
    assert :crypto in Application.spec(:wotex_profiles, :applications)
    assert Application.spec(:wotex_profiles, :mod) in [nil, []]
  end
end
