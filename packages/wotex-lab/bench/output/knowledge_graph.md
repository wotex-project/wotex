# Knowledge graph generation and representations

`Wotex.Lab.Graph` over its real subject: this Lab checkout with the
documentation tree `Wotex.Lab.Documentation` locates, the specification
catalogue decoded before the run, a fixed source revision and a fixed
generation time. For this run the graph has 250 nodes and 526
edges. The subject changes with the repository, so results from
different commits are not directly comparable.

`generate` is `Wotex.Lab.Graph.generate/1`: reading the source index and
source cohort (decoded with `Wotex.JSON.decode/2`), the completion plan,
the fixture manifests with a check of each fixture's input and expected
output digests, the README, the cookbook notebooks and every
documentation page; digesting the package source tree (`lib`, `priv`,
`mix.exs`, `README.md`, `CHANGELOG.md`); and joining them with the
cookbook catalogue and the scenario, adapter and seam descriptors into
one validated graph. `render ecosystem.ttl (Turtle)`,
`render asyncapi.yaml` and `render llms.txt` are
`Wotex.Lab.Graph.render/2` for the representations the Lab serializes
itself: RDF 1.1 Turtle, the AsyncAPI document through the block YAML
emitter, and `llms.txt`. Turtle and YAML quote string literals with
`Wotex.JSON.encode/1`. The representations that are a projection passed
whole to `Wotex.JSON.encode/1` are left out.
`answer every ownership question` is `Wotex.Lab.Graph.answer/2` for each
of the 8 ownership questions. Every job compares its
result with the value computed before the run.


## System

Benchmark suite executing on the following system:

<table style="width: 1%">
  <tr>
    <th style="width: 1%; white-space: nowrap">Operating System</th>
    <td>macOS</td>
  </tr><tr>
    <th style="white-space: nowrap">CPU Information</th>
    <td style="white-space: nowrap">Apple M5 Pro</td>
  </tr><tr>
    <th style="white-space: nowrap">Number of Available Cores</th>
    <td style="white-space: nowrap">18</td>
  </tr><tr>
    <th style="white-space: nowrap">Available Memory</th>
    <td style="white-space: nowrap">48 GB</td>
  </tr><tr>
    <th style="white-space: nowrap">Elixir Version</th>
    <td style="white-space: nowrap">1.20.2</td>
  </tr><tr>
    <th style="white-space: nowrap">Erlang Version</th>
    <td style="white-space: nowrap">29.0.4</td>
  </tr>
</table>

## Configuration

Benchmark suite executing with the following configuration:

<table style="width: 1%">
  <tr>
    <th style="width: 1%">:time</th>
    <td style="white-space: nowrap">3 s</td>
  </tr><tr>
    <th>:parallel</th>
    <td style="white-space: nowrap">1</td>
  </tr><tr>
    <th>:warmup</th>
    <td style="white-space: nowrap">1 s</td>
  </tr>
</table>

## Statistics



__Input: wotex-lab checkout__

Run Time

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Deviation</th>
    <th style="text-align: right">Median</th>
    <th style="text-align: right">99th&nbsp;%</th>
  </tr>

  <tr>
    <td style="white-space: nowrap">render llms.txt</td>
    <td style="white-space: nowrap; text-align: right">66.83 K</td>
    <td style="white-space: nowrap; text-align: right">14.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;51.23%</td>
    <td style="white-space: nowrap; text-align: right">13.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">27.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">answer every ownership question</td>
    <td style="white-space: nowrap; text-align: right">10.63 K</td>
    <td style="white-space: nowrap; text-align: right">94.11 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;26.95%</td>
    <td style="white-space: nowrap; text-align: right">90.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">244.06 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render asyncapi.yaml</td>
    <td style="white-space: nowrap; text-align: right">6.57 K</td>
    <td style="white-space: nowrap; text-align: right">152.14 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;49.64%</td>
    <td style="white-space: nowrap; text-align: right">182.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">294.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render ecosystem.ttl (Turtle)</td>
    <td style="white-space: nowrap; text-align: right">0.137 K</td>
    <td style="white-space: nowrap; text-align: right">7299.66 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.75%</td>
    <td style="white-space: nowrap; text-align: right">7322.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">7720.52 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">generate</td>
    <td style="white-space: nowrap; text-align: right">0.0294 K</td>
    <td style="white-space: nowrap; text-align: right">34057.49 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.85%</td>
    <td style="white-space: nowrap; text-align: right">33736.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">40661.67 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">render llms.txt</td>
    <td style="white-space: nowrap;text-align: right">66.83 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">answer every ownership question</td>
    <td style="white-space: nowrap; text-align: right">10.63 K</td>
    <td style="white-space: nowrap; text-align: right">6.29x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render asyncapi.yaml</td>
    <td style="white-space: nowrap; text-align: right">6.57 K</td>
    <td style="white-space: nowrap; text-align: right">10.17x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render ecosystem.ttl (Turtle)</td>
    <td style="white-space: nowrap; text-align: right">0.137 K</td>
    <td style="white-space: nowrap; text-align: right">487.85x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">generate</td>
    <td style="white-space: nowrap; text-align: right">0.0294 K</td>
    <td style="white-space: nowrap; text-align: right">2276.12x</td>
  </tr>

</table>



Memory Usage

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">render llms.txt</td>
    <td style="white-space: nowrap">6.73 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">answer every ownership question</td>
    <td style="white-space: nowrap">6.54 KB</td>
    <td>0.97x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">render asyncapi.yaml</td>
    <td style="white-space: nowrap">193.63 KB</td>
    <td>28.75x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">render ecosystem.ttl (Turtle)</td>
    <td style="white-space: nowrap">6046.97 KB</td>
    <td>897.93x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">generate</td>
    <td style="white-space: nowrap">15505.36 KB</td>
    <td>2302.42x</td>
  </tr>
</table>