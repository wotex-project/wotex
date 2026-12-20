# Zigbee UART reporting evidence

On 2026-12-20 the three toolchains below ran the
[private reporting cases](../specs/WZG.03-hardware-evidence.md#reporting-observations)
from `packages/wotex-zigbee` at commit
`8afbd1321b1e77220e52cc42c2169f46f35842cf`, package tree
`bb393e96e0b0d207fee7547444f91d316fa86f1a`. Circuits.UART 1.7.0 opened
the private slave allocated by the independent Python peer. The peer
supplied the only discovery entry. The network, verifier, firmware digest
and endpoint roles were synthetic.

## Results

| Host | Elixir / OTP | Hex | Python | Package | Repeated UART | Installed UART |
| --- | --- | --- | --- | ---: | ---: | ---: |
| macOS 27.2.1 arm64 | 1.18.4 / 27.3.4.18 | 2.5.1 | 3.15.3 | 402 | 160 | 48 |
| macOS 27.2.1 arm64 | 1.20.2 / 29.0.4 | 2.5.1 | 3.15.3 | 402 | 160 | 48 |
| Ubuntu 24.04.4 arm64, Linux 6.8.0-147 | 1.20.2 / 29.0.4 | 2.8.0 | 3.12.3 | 402 | 160 | 48 |

All runs passed. Each package run included 401 tests and one doctest.
Each row then ran the 16 serial cases ten times and installed all three
archives in separate consumers. The installed checks required 59 Zigbee
and eight UART modules, passive applications and unchanged module and
driver bytes across each suite. An archive contained 63 regular files.
All three inventories agreed on paths, modes, sizes and bytes. Entry
order differed between the macOS and Linux archives.

## Observations

- Changing the pinned digest on reopen prevented handoff despite a
  matching version. Reset on a connected UART required new negotiation
  and a fresh interview. The previous report stayed stale.
- The 300 ms reporting window excluded two indications from the interview.
  A sequence of 254, 255, 255, 0 and 1 yielded four values and one repeat.
  A different endpoint did not count. A new owner reproduced the cohort
  digest and a changed inventory pin changed it.
- Requiring five reports or limiting the gap to one millisecond failed
  the limits. Silence preserved the entire gap. Network drift and a
  client-only cluster prevented collection.
- An unsecured report, wrong route, null, duplicate attribute and wrong
  type produced five rejections. Recovery from the damaged 29-byte packet
  counted 29 discarded bytes. A separate backed-up queue lost at least
  six events. Neither sample met the limits.

No physical port, coordinator, device, radio, battery, long-duration soak
or certification was exercised. The [earlier cases](uart-interview-2026-12.md)
remain scoped to their original inputs.

## Reproduction

Run the following from the repository root for each toolchain. Use a fresh
absolute output path per archive. Retain the SHA-256 independently before
the three separate installations on each toolchain. The serial repetitions
used seeds 1 through 10 on the minimum and Linux lanes and ten runs of
seed 0 on the current Mac lane.

```sh
mix pkg wotex-zigbee test
mix pkg wotex-zigbee test test/wotex/zigbee/serial_pty_test.exs --seed "$SEED"
mix pkg wotex-zigbee hex.build --output "$ARCHIVE"
MIX_ENV=test mix pkg wotex-zigbee run --no-start bin/check_archive.exs --uart-consumer \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
```

| Input | SHA-256 |
| --- | --- |
| `Current Mac archive` | `e11f78eb9955cad501f9d5d4920240cbf7bd165a32125b55ecb4161e7eec2392` |
| `Minimum Mac archive` | `e11f78eb9955cad501f9d5d4920240cbf7bd165a32125b55ecb4161e7eec2392` |
| `Linux archive` | `25618875b363e46f3ada835dbe1e779bf4305b969405b57af27f9222c595f801` |
| `Current Mac driver` | `fe70bf3a0c913037f589259e8477d51f5b3e9887609671b5629a7ed7790079f9` |
| `Minimum Mac driver` | `75be7690c1dded92f4ec14dae7c0ae3b7b9dc72badc765d387d19865fd00f8d7` |
| `Linux driver` | `7e8a17a3b6851989e37d44fe7e7cce451a0d222490effa85c6b9471af4bcc8e9` |
| `mix.lock` | `33df14c3adba4cfea533e6a85cf4ce1040d4fe707cd9ada218bfe2ce7213a93d` |
| `test/support/archive_helper.exs` | `c42372f2cb98f30950441d3ab05cb5ddbf31b09894f3e9b1e4752ca9fa72388a` |
| `test/support/pty_uart.ex` | `219ff1ccd4077bf885a0158ea6ac3c98be18777d0f7bcab955efaa39d395cfb8` |
| `test/support/reporting.exs` | `cab4577b6466548a1f8ac4abb0776f675985f09c874fb3af7f3e8a1249fba428` |
| `test/support/znp_pty.py` | `6766950f13d8d3fc9b558800eb597261c8c6551de270bf02ce036e8d7e3f8630` |
| `test/wotex/zigbee/serial_pty_test.exs` | `fb02d042480b4929b853ba4608a69a8337045b2da83722ce137d986c63bfee46` |
| `elixir_make 0.10.1` | `ce1eaa234bc87f0279718e793fd6f8ad35b4e8ee8d412329e3879eee8d40adba` |
| `circuits_uart 1.7.0` | `a3a4b82bfe4df9b6c7d1626ece9b630a3d8ab3efde589bd1039e364c958e8b2a` |
| `bin/archive_members.exs` | `372a1c99dad941e5f52ee0d73c9e6266ef363f3b032caab969ff6a5deed759a2` |
| `bin/check_archive.exs` | `229c763a8ba99b6ceb9aadb4a8d24fb451c3972e3da725aacfd7b244aed2a939` |
