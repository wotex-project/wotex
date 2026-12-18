# Generic protocol, profile-reader and streaming delivery

Version: 1.2.0. Updated: 2026-12-18. Status: accepted build order.
Implementation: bounded WPF reader/compiler/authoring APIs are implemented;
the [installed stream consumers](../packages/wotex-streams/provenance/installed-streams-2026-12.md)
exercise local waveform delivery and an offline RTP receiver. Live protocol
qualification remains open.
The owning catalogues retain exact implementation and software-evidence scope.

## Outcome and prerequisites

Support independently supplied sensor/device definitions through installed
protocol mechanics without growing a device-model catalogue inside WoTEx.
Ordinary protocol clients remain usable without profile interpretation, routines
or streaming. The [allocation decision](profile-and-stream-boundary.md) owns
scope; WPF.01–03 and WST.01–02 own the new concrete producer targets.

`wotex_profiles` and `wotex_streams` are optional independent projects in
`tooling/packages.yaml` and the generated family catalogue. This plan adds no dependency, SDK or runtime registry;
its stages retain the distinction between existing WPF APIs and remaining joins.

| Stage | Work and dependency | Exit obligation |
| --- | --- | --- |
| GP0 allocation | Review all producer/consumer profile, routine and media references against the decision | One owner for protocol, reader, external definitions, component processing and consumer authority; no worldwide model catalogue |
| GP1 reader values | WPF.01 schemas, pure Profile/Registry/Definition/Limits and exact unit descriptors | Unknown quantity IDs admitted as inert supplied descriptors; no hard-coded sensor enum, remote fetch or implicit identity |
| GP2 interpretation | WPF.02 compiler/projection and explicit installed selector/codec ports | Independent conversion/null/quality vectors, selected closure only, bounded work and deterministic output |
| GP2A authoring tools | WPF.03 exact installed-contract export, draft finalizer, shared diagnostics/CLI | Schema/semantic/check parity, hash/DAG oracle, bounded report/step counters; no provider or model catalogue |
| GP3 industrial counterexample | Public Modbus/OPC UA or supported SDK adapter plus external multi-channel definitions | Previously unseen pressure/model data works without editing reader; register/quality/timestamp semantics preserved; no physical claim from peer |
| GP4 second consumer | Another independent archive consumer and WRO.05 bridge | Same interpretation without shared private state; v1 routines reject unsupported dimensions/shapes rather than coerce |
| GP5 consumer authoring/delivery | Consumer-local templates, private draft/source custody, manual review/import; optional bounded generation after manual path | Exact immutable closure/basis, independent fixture evidence, stale/repair/authority/mode failures; no shared repo or automatic activation |
| GP6 stream values | WST.01 public stream descriptor/frame/status/port schemas and scripted peers | Bounded framing/credit/lifecycle, discontinuity and truthful timing; no media processing required |
| GP7 first protocols | WST.02 allocation: qualify each selected Sendspin/RTSP/RTP or other profile under its own exact contract | Independent protocol peers and security/clock/loss tests; no conversion between unrelated protocols by name |
| GP8 media component join | Independently selected playback/capture or surveillance component uses stream ports | Protocol evidence separate from decode/render/inference evidence; source consent and application state remain consumer-owned |
| GP9 delivery milestone | Archive, passive load, public boundaries, docs/native checks of changed owners | Current claimed cells have exact artifacts/results; no unrelated all-package or Dialyzer sweep |

GP3 does not require physical hardware to establish the reader seam; actual
device/cohort qualification is a separate consumer gate. Existing legacy
admission stays narrow until the new consumer join passes. Focused mechanism
checks accompany each stage; full changed-package/native gates run at stable
milestones. Benchmarks require an explicit workload/invocation, not guessed
throughput from the number of supported profiles.

## Checking the same measurement across GP3 and GP4

The [EdgeX 4.0 device profile](https://docs.edgexfoundry.org/4.0/microservices/core/metadata/details/DeviceProfile/)
puts ordered transforms such as scale and offset in the SDK. A consumer that
supplies engineering values to a profile expecting raw counts can therefore
produce plausible readings in the right unit at the wrong magnitude. The
[interpreter](../../packages/wotex-profiles/lib/wotex/profiles/interpreter.ex)
checks the declared basis and applies the selected conversion. A value within
both ranges cannot by itself reveal an upstream conversion.

The [reader comparison](../packages/wotex-profiles/provenance/compilation-2026-10.md)
and [two extracted consumers](../packages/wotex-routines/provenance/external-input-execution-2026-10.md)
already exercise bounded software paths. Reuse those cases for their recorded
inputs. The [installed Modbus comparison](../packages/wotex-routines/provenance/installed-measurement-2026-12.md)
records the two adapter output domains for this binding. A different adapter
needs its own comparison before the same interpretation can be reused.

For GP3, record the installed adapter's output domain for each channel. Use
an independent peer with a non-identity conversion, a sentinel and a second
channel already in engineering units. For example, 40 counts at scale 2 and
offset 3 gives 83. The second channel reporting 83 directly must also give 83.
A result of 169 exposes double conversion. Check source and receipt times,
quality and unit alongside the value. A raw sentinel must stay invalid even
if the arithmetic would produce an ordinary reading. Resolve ambiguous
adapter semantics before accepting the binding.

For GP4, repeat from installed archives in the second host. Compare the
inert proposals against the peer's expected values before applying the
[separate routine mapping](../packages/wotex-routines/specs/WRO.05-external-profile-inputs.md).
Keep a valid reader result for an unsupported routine dimension visible as
such. After a capture epoch change, replaying the old report against the new
projection must fail as stale. Record selected channel count and work against
the declared limits. Run the two software consumers with
`mix pkg wotex-routines run --no-start bin/check_archive.exs --measurement-consumers`.
The first reads holding registers 4 and 5 from a loopback peer without
Routines installed. The second decodes independent Modbus response bytes,
then checks the routine dimension refusal. Both select two channels and
one definition, repeat with a one-channel ceiling and reject the previous
capture epoch. The register supplies no source timestamp. Each host supplies
its own receipt time. The comparison covers this synthetic binding only.

## Language and dependency allocation

Core, reader values and interaction adapters use Elixir/OTP public ports.
A selected protocol may use C/C++/Rust/native SDK processes under its own
custody. Generic stream delivery does not require FFmpeg, GStreamer, a DSP
engine, Core Audio, an NVR or a streaming-service account. A consumer component
may select those independently. Exact versions/source/notice inventories are
entry artifacts of each implemented profile, not inferred from research.

Consumer-owned profiles supply data, compatible notices, semantic identities
and test vectors. Public templates ship in consumer releases; private drafts
remain private. Optional exported bundles are explicitly imported and locally
reviewed. No automatic download or trusted-code compilation is introduced.
An installed binding registration owns its selector grammar and supported
operations; data cannot resolve an arbitrary module or native executable.

## Review record and continuation

Walk: unseen scalar sensor -> external definition/profile -> pure projection ->
consumer-qualified observation -> explicit application decision. Adverse walk:
changed firmware/definition while a command is pending -> stale basis -> refused
unsent work/unknown handed-off outcome, never automatic retry or wider capability.

Walk: camera/source -> negotiated stream -> bounded packet delivery -> selected
decoder/recorder/display. Adverse walk: packet loss/clock step/takeover -> gap and
new epoch or retirement -> consumer sees uncertainty; packet timestamps cannot
prove a rendered image or synchronized speaker.

These are reviewed design traces, not execution. A code-discovered gap revises
the owning contract/catalogue before support or privilege is broadened.

Authoring walk: consumer's installed contract + permitted source passages ->
manual/AI draft -> mechanical finalization -> shared semantic/binding validation
and independent fixtures -> consumer review -> separate current admission.
Adverse walk: schema-valid wrong mapping or binding change during review ->
incompatible/unresolved/stale refusal; no confidence override or active change.
The [research decision](consumer-profile-authoring-research.md) records the
primary sources and rejected mandatory-catalogue/provider allocations.
