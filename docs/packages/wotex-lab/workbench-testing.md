# Test the Workbench

These optional [Workbench](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/hosts/workbench/README.md)
checks run separately from `mix check`. The table lists the extra tools
for each check. For other Lab checks, see [Test lanes](test-lanes.md).

A passing check says something about the versions that were tested. It is no certificate for
accessibility and does not cover every browser.

| Check | Needs |
| --- | --- |
| [The pages](#the-pages-in-a-browser) | Chromium |
| [Modbus rooms](#modbus-rooms) | Chromium and Docker |
| [Storybook](#storybook) | Chromium |
| [The documentation](#the-documentation-in-a-browser) | Chromium, Firefox for one of the checks |
| [Standalone external collector](plans/qualification.md#external-collection-without-a-dashboard) | Pinned Prometheus agent only |
| [Collector and session isolation](#collector-and-session-isolation) | Pinned Prometheus agent and Chromium |
| [Optional Grafana import](#grafana) | Docker |
| [Optional dashboard rendering](plans/qualification.md#external-collection-in-chromium) | Pinned Prometheus agent, Docker and Chromium |
| [The release archive](#the-release-archive) | A built documentation site for the complete check |
| [The container](#check-the-container) | Docker and a built image |

Commands start in `packages/wotex-lab/hosts/workbench`, unless the text says otherwise.

## Prepare

For standalone metrics collection, follow the
[collector instructions](plans/qualification.md#external-collection-without-a-dashboard).
For browser checks, prepare the frontend and Chromium.

```sh
WOTEX_PATH_DEPS=1 MIX_ENV=test mix deps.get --check-locked
pnpm install --frozen-lockfile
pnpm exec playwright install chromium
pnpm run build
WOTEX_PATH_DEPS=1 pnpm run check:browser:documentation
```

The last command already runs the documentation tests with a small example site. Tests block all
requests to other servers.

Documentation search uses Pagefind 1.5.2, which `pnpm install` puts in `node_modules/.bin/pagefind`.
`--pagefind-executable` selects another one.

## The pages in a browser

From the root of the repository:

```sh
pnpm --dir packages/wotex-lab/hosts/workbench run build
pnpm --dir packages/wotex-lab/hosts/workbench run storybook:build
WOTEX_LAB_E2E=1 mix pkg wotex-lab cmd --cd hosts/workbench mix test test/e2e
```

The tests start the Workbench on a free local port. They cover the board, connections, experiments,
approval, pins, downloads, lost connections, narrow windows and pages without JavaScript.
`test/e2e/rehearsal_test.exs` exercises a [capability rehearsal](labs/simulators.md#rehearse-a-change)
with keyboard input, session isolation and accessible controls at 320 and 1280 CSS pixels. `mix test`
alone skips them and starts no browser. Continuous integration runs them.

| Command | Runs only |
| --- | --- |
| `pnpm run check:browser:islands` | Lost connections and Svelte parts that fail to load |
| `WOTEX_LAB_E2E=1 mix test test/e2e/storybook_islands_test.exs` | Storybook in the development server |

## Modbus rooms

```sh
WOTEX_LAB_E2E=1 WOTEX_LAB_SIMULATORS=1 mix test test/e2e
```

This also starts a simulated device with PyModbus in Docker. The tests read, approve, write and read
back a value, and stop the device in between.

## Storybook

`pnpm run storybook:build` builds the static version. The browser tests open every story in light, dark
and high contrast, and with both settings of the system, and check the colours and accessibility.

To see one yourself, use the appearance menu, or a link such as
`iframe.html?id=components-canvas--connected&viewMode=story&globals=appearance:dark`.

## The documentation in a browser

These checks use a complete site from `mix wotex_lab.docs.build`. Use only one that you trust. Copy its
hidden `.wotex` directory too: `.wotex/hosted-site.json` must have version 2. If a file was changed, the
site is refused and the previous one stays.

### Check a few pages

Set `PUBLICATION` to the absolute path of the site.

```sh
WOTEX_PATH_DEPS=1 WOTEX_LAB_E2E=1 WOTEX_LAB_DOCUMENTATION=1 \
  WOTEX_LAB_DOCUMENTATION_ARTIFACT="$PUBLICATION" \
  mix test test/e2e/documentation_publication_test.exs \
  --include documentation_publication --warnings-as-errors
```

This compares all addresses and digests with the site in the Workbench. Chromium opens a few pages of
each package in two widths, checks accessibility and uses the search. For a site that was built for
`/docs/`, the Workbench and the static pages must also have the same text and links.

### Check every page

Set three variables:

| Variable | Value |
| --- | --- |
| `PUBLICATION` | Absolute path of the site |
| `DIGEST` | Its `sha256:` digest, which you checked yourself |
| `RESULTS` | A new, empty directory outside the repository and the site |

Then run this in a new shell, because it changes the environment:

```sh
set -eu
export WOTEX_PATH_DEPS=1 WOTEX_LAB_E2E=1 WOTEX_LAB_DOCUMENTATION=1
export WOTEX_LAB_DOCUMENTATION_ARTIFACT="$PUBLICATION"
export WOTEX_LAB_DOCUMENTATION_DIGEST="$DIGEST"
export WOTEX_LAB_DOCUMENTATION_BATCH_DIR="$RESULTS"
file=test/e2e/documentation_publication_test.exs
total=$(elixir -e '
  [path] = System.argv()
  routes = JSON.decode!(File.read!(path))["routes"]
  IO.write(Integer.to_string(div(length(routes) + 63, 64)))
' "$PUBLICATION/site-manifest.json")
i=1
while [ "$i" -le "$total" ]; do
  WOTEX_LAB_DOCUMENTATION_BATCH="$i" \
    mix test "$file" --only documentation_batch --warnings-as-errors
  i=$((i + 1))
done
mix test "$file" --only documentation_coverage --warnings-as-errors
```

Each run checks up to 64 pages and writes its results. The last command fails if a result is missing,
extra or changed. After a failure, start again with a new directory. Do not change the site, the
repository or the browser in between.

### Compare every page in Firefox

This compares the pictures of whole pages between the Workbench and two static sites. You need two
copies from the same build: one for the root, and one for a path such as a repository name. Set
`PREFIXED` and `PREFIXED_DIGEST` for the second one. In the script above, add this before `i=1`:

```sh
export WOTEX_LAB_E2E_BROWSER=firefox
export WOTEX_LAB_DOCUMENTATION_PREFIXED_ARTIFACT="$PREFIXED"
export WOTEX_LAB_DOCUMENTATION_PREFIXED_DIGEST="$PREFIXED_DIGEST"
export WOTEX_LAB_DOCUMENTATION_THEME=light
export WOTEX_LAB_DOCUMENTATION_BATCH_DIR="$RESULTS"
file=test/e2e/documentation_height_test.exs
```

All three pictures must be exactly the same. Repeat it with `dark` and `contrast`, each with a new
directory. It does not replace the check in Chromium.

## Collector and session isolation

This optional browser check exercises the session boundary in
[WLB.14](specs/WLB.14-external-collector.md). It uses the Workbench's
own measurements page and an in-memory receiver. It needs no database,
dashboard, container engine or account. Prepare the browser assets and
the [standalone collector](plans/qualification.md#external-collection-without-a-dashboard)
first. Leave dashboard and database switches unset.

```sh
WOTEX_LAB_PROMETHEUS="${WOTEX_LAB_PROMETHEUS:?set the pinned binary path}" \
  WOTEX_PATH_DEPS=1 WOTEX_LAB_E2E=1 WOTEX_LAB_E2E_BROWSER=chromium \
  mix test test/e2e/collector_isolation_test.exs --warnings-as-errors
```

Check that captured host samples leave a fresh session empty. Run an
experiment in the browser and compare its displayed and frozen samples
with the session's own records. Interrupt and restore collection, then
stop the agent. Verify that a later experiment still records new data
and leaves the earlier dataset unchanged. An unrelated session must
remain empty throughout. These results cover the Workbench. A separate
dashboard import is optional.

## Grafana

This tests the optional dashboard format. A local Grafana image alone
cannot select this check, including in the reference consumer. Metrics
collection, CI and deployment work without it. See the
[separate browser check](plans/qualification.md#external-collection-in-chromium)
for rendered values.

The test imports the downloaded dashboard with all 43 panels and runs every query. It does not pull
images, so do that first:

```sh
docker pull grafana/grafana:13.2.2@sha256:ac461fb352abc50da10a51c7d02462e9c05488f11f53f14b3ad79a8145f638a0
docker pull greptime/greptimedb:v1.1.4@sha256:9726587eac95d0360755254cd59a528dbf48abfdf268478aea6a644f62afe44c
WOTEX_LAB_GRAFANA=1 WOTEX_PATH_DEPS=1 mix test test/wotex_lab_workbench/grafana_import_test.exs
```

It removes its containers afterwards. It does not look at the panels in a browser, and does not test
other versions or a Prometheus server.

## The release archive

This builds the release, unpacks it in a new directory and starts it. From `packages/wotex-lab`:

```sh
WOTEX_PATH_DEPS=1 mix run --no-start bin/check_workbench_archive.exs \
  --documentation-root "$PUBLICATION" --hosted-digest "$HOSTED_DIGEST" \
  --output "$OUTPUT"
```

| Option | Meaning |
| --- | --- |
| `--documentation-root`, `--hosted-digest` | A site for `/docs/`, and the `sha256:` digest of its `.wotex/hosted-site.json`. Give both or none. Without them, a small example is used |
| `--output` | A new directory for the results |
| `--browser` | Also runs two experiments in Chromium, one of them with the Svelte parts blocked. With a site, it first compares the documentation in two widths |

If a site does not match its digest, the check fails. It does not use the example instead.

## Check the container

`elixir ../../bin/check_oci_source.exs` checks the `Dockerfile` without Docker. With
`WOTEX_LAB_OCI_CHECK=1`, Docker checks it too, but does not build it.

To test an image that you built, set `WOTEX_LAB_OCI_IMAGE` to its ID (`sha256:` and 64 characters, not a
tag) and `WOTEX_LAB_OCI_OUTPUT` to a new directory. From the root of the repository:

```sh
elixir packages/wotex-lab/bin/check_oci_runtime.exs \
  --image "$WOTEX_LAB_OCI_IMAGE" --output "$WOTEX_LAB_OCI_OUTPUT"
```

It checks the user, limits, permissions and network of the container. Then it opens all pages, runs an
experiment, approves an Action and stops the container. The logs and results are in the directory. The
container is removed, also after a failure.
