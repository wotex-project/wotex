[architecture, expected_elixir, suite] = System.argv()
^architecture = to_string(:erlang.system_info(:system_architecture))
^expected_elixir = System.version()
~c"/sysroot/usr/lib/erlang" = :code.root_dir()
~c"17.0.6" = :erlang.system_info(:version)
"29.0.6" = File.read!("/sysroot/usr/lib/erlang/releases/29/OTP_VERSION") |> String.trim()

Code.require_file("test/test_helper.exs")
Code.require_file("test/wotex/zigbee/#{suite}_test.exs")
