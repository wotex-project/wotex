# Pressure readings from two installed Modbus consumers

On 2026-12-18 both applications built by
`mix pkg wotex-routines run --no-start bin/check_archive.exs --measurement-consumers`
passed one test each on Elixir 1.20.2 and Erlang/OTP 29.0.4. The source
was `packages/wotex-routines` at repository commit
`172b841f82bef0631cf151f4d42b72579a54c744` with the sibling archives below.
The archive check compared the extracted source against that checkout.

Commit `57f6f77e360f039c950b195c95d4280097150853` contains the same
Git tree as the tested revision.

## Checks before reading

Each host compiled in a separate VM, then ran its test without compilation
or application startup. Both rejected the unsupported fingerprint operator
`prefix` at `/fingerprint/0`. The client in the first host and the codec in
the second stayed unloaded through refusal. Their positive cases loaded
the corresponding modules.

Both hosts checked the profile digest
`1d0377a9df165b83f423517882ff2ec830a87fbccb58f700e191e1fb28db55aa`.
The TCP host also pinned the selected closure and the capture. A valid
profile revision and a replacement capture with a newly computed digest
each returned `review_required` without invoking the read callback. That
decision belongs to this synthetic consumer.

## What reached the reader

Both hosts interpreted the unsigned register word as a signed 16-bit value
before passing it to Profiles. The installed binding identified the channel.
Only the counts channel required a scale and offset.

| Register | Word | Reader input | Required proposal in both hosts |
| --- | --- | --- | --- |
| 4 | `0028` | 40 counts | 40 × 2 + 3 = 83 Pa, usable |
| 5 | `0053` | 83 Pa | 83 Pa, usable |
| 4 | `ffff` | −1 sentinel | Null, invalid with reason `profile_sentinel` |

An accidental second conversion would return 169 Pa. Both tests checked the
actual value, unit, quality, absent source time and unchanged host receipt
time. They selected two channels with one definition, refused a one-channel
ceiling and rejected each old report after replacing the capture epoch.

The first host used the Modbus TCP client with an independently encoded
loopback peer. It checked the read addresses and quantities and confirmed
that Routines was absent. The second host used literal response bytes with
the public codec, rejected a different transaction ID and checked the
[separate routine mapping](../specs/WRO.05-external-profile-inputs.md).
Each usable pressure proposal remained available to the reader while
`InputMapping.digest/3` returned `incompatible_dimension`.

These results cover the synthetic registers and installed software only.
Physical calibration, authority to use a reading and other adapter conventions
need their own evidence.

## Reproduction inputs

All digests use SHA-256. The source locks belong to the indicated package
directories under `packages/`. The two independent builds resolved identical
consumer locks.

| Package | Archive | Source lock |
| --- | --- | --- |
| `wotex` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` | `5e88b1d36341f981429619df7b9af3312e0d94a2b718f05be08097a920491530` |
| `wotex-continuum` | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` | `5e88b1d36341f981429619df7b9af3312e0d94a2b718f05be08097a920491530` |
| `wotex-runtime` | `70b8d64576bce7f1b994161047d1c59dcb6e4f608e545233895ed7f5c987af9a` | `44cabc12618120eb03e6b8306dfb93b8293a21d168fecd119af6bf6fc96a2e41` |
| `wotex-profiles` | `1dce1dfcba98ab9fa157391cc1ab3946edc1e6f55524e99fb28b6c8b2936ff28` | `c268405a90172993a5438e1555866faecb3458c3332861897575bfd12570811e` |
| `wotex-modbus` | `de9b0aaed44d9e6c718719495aada370d65e6a1d34f15a056ddba57edccfbeab` | `f0d057b664755329c58f06df3df46c4c178b314c40e1d3fba677ec1d17de6219` |
| `wotex-routines` | `50015ed4ac27aa3f47eb792c7130a78077efd9c9d2c4953a865cfb54cf95b369` | `f1b4cbefa208d63a808bf822215a04a237895bf87c792b690fee1a398c31ae8e` |

| Routines input | SHA-256 |
| --- | --- |
| `bin/check_archive.exs` | `025b5c5a795e5169d8763726dfed412f02538ac4ee2ef9867a08f9575c144cb2` |
| `test/support/archive/registers_consumer.exs` | `c1e0f5656206b4a0935f390ba5499f22bdf7886b8a5e30d803238d6b1dbd5695` |
| `test/support/archive/pressure_consumer.exs` | `811022b65cc0328bc560ce5b6bf5c235d430da90b0f88bbc99be479410524260` |
| `test/support/archive/pressure.json` | `07e35cdb8ed4299e934435d87bf383aafc315eb76f11377071afb0a29502ead1` |
| `priv/vectors/wro-05-input.json` | `dbbb5a65af5f8a875174ebcd7ff547f3eb8c688cd31473a0314674bdf23ed6ed` |
| Both consumer locks | `ed41f04d85c5ab5aeaf124bb2223d5880b0b95650a745cb6f6b7b94ad40f0845` |
