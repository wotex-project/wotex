# Rust OPC UA peer dependencies

The local async-opcua crates come from
[async-opcua 0.19.0](https://github.com/FreeOpcUa/async-opcua/tree/9ad28fc011002398f2e8a95696a50408a14531d9)
and retain the upstream [MPL-2.0 license](async-opcua-LICENSE.md).
The released crate archives used for the time migration have these SHA-256 digests.

| Crate | SHA-256 |
| --- | --- |
| `async-opcua-core-0.19.0` | `0cae09e236a1b345eb62b2b16bbff01902b564b6fb40e5c72675ebb4cd8dd240` |
| `async-opcua-crypto-0.19.0` | `07b4d6264f9ffb7850ca6fa1014f501c9cce5f87015912f7928234c1d795b430` |
| `async-opcua-types-0.19.0` | `ed08403ae2d0af9010420612d953f8edf65e1cdd3b0fa092009fc8ec08d82f9e` |

Core, crypto, server and types use [time 0.3.55](https://docs.rs/time/0.3.55/time/)
for signed durations, UTC timestamps and local offsets. The published namespace
uses the narrow `DateTimeUtc` microsecond constructor retained by the types crate.
Its otherwise unchanged generated data stays in the registry dependency.
The peer exercises the existing fixture changes in the server and nodes crates.
Imported Rust sources use LF line endings.

`Cargo.lock` fixes the online fetch and offline build graph. The release build
also runs the peer's tests for signed OPC UA ticks, UTC text and the generated
namespace timestamp.
