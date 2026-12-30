# Compare the installed camera with an independent publisher

The [protected camera profile](../../../../docs/packages/wotex-streams/specs/WST.04-protected-camera.md)
uses one authenticated TLS session. The ordinary package check runs a
private TLS server with a generated certificate. This optional comparison
also runs a separate MediaMTX server and an FFmpeg test-pattern publisher.
No camera, broker, host listener, playback, browser or cloud service is
involved.

## Prepare the experiment

Use the repository toolchain, an available Docker daemon with Linux
containers and a local temporary directory that Docker can bind mount.
Run from the repository root in an isolated development environment.
Only the pulls need registry access. The archive check uses the prepared
Mix environment. The two image references are also fixed in
[camera_containers.exs](camera_containers.exs).

```sh
docker pull bluenviron/mediamtx@sha256:5eaaa67d61e2202458684c8b7da2c4f91f9536970a69db37858b3044a8b016d0
docker pull elixir@sha256:ab1405bf5e3d6402d2bb76e60ebb923118f00538fcb3570320d0743f3bc4ec90
MIX_ENV=test mix pkg wotex-streams run --no-start bin/check_archive.exs --camera
```

The server image is the [MediaMTX FFmpeg variant](https://mediamtx.org/docs/kickoff/install).
The second image runs Elixir with the extracted consumer’s compiled
library and private test inputs. Both run as UID and GID 65534 with a
read-only root, no capabilities, one CPU and 256 MiB each. Docker starts
the server with networking disabled. The client joins that loopback
namespace. Neither receives a Docker socket or a host network interface.
The publisher creates a 320 × 184 moving test pattern at five frames per
second. Its local ingest and the authenticated reader use different ports.

## Interpret the results

1. A changed leaf digest must prevent credential retrieval. A rejected
   login must never produce a reader. The client can observe
   `unauthorized` or `unknown_handoff` if the server reply misses the
   deadline. Require the independent server’s denial as well.
2. With a fresh Session and the correct route, require one reader and
   four credential resolutions. Release the tokens for at least 24
   packets, including FU-A fragments. Wait for a sender report with a
   positive packet count. Require confirmed TEARDOWN and local cleanup.
3. Compare the implementation and vector digests against the extracted
   files. Record the repository revision, package path, image references,
   archive digest, aggregate counts and cleanup result. Packet counts and
   sizes depend on scheduling. The result establishes this selected
   synthetic exchange only.
4. Require zero remaining children, containers and fixture directories.
   The runner labels only its own containers and removes them on error
   too. Do not retain server logs, generated credentials, certificates
   or media. If Docker becomes unavailable, check the interrupted run’s
   `wotex.camera` label and private fixture directory before retrying.

For deterministic timing, loss and malformed-packet checks use
`mix pkg wotex-streams test test/wotex/streams/secure_camera_test.exs test/wotex/streams/secure_camera_wire_test.exs`.
These tests use no containers.
