# Knowledge graph generation and representations

`Wotex.Lab.Graph` over its real subject: this Lab checkout with the
documentation tree `Wotex.Lab.Documentation` locates, the specification
catalogue decoded before the run, a fixed source revision and a fixed
generation time. For this run the graph has 260 nodes and 558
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
`Wotex.JSON.encode/1`. The JSON-LD and OpenAPI jobs build maps and
compare them with the expected projection before JSON encoding.
This measures how edges are grouped by source and how paths,
responses and schemas are assembled.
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
    <td style="white-space: nowrap">3</td>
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
    <td style="white-space: nowrap">project openapi.json</td>
    <td style="white-space: nowrap; text-align: right">200.49 K</td>
    <td style="white-space: nowrap; text-align: right">4.99 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;951.46%</td>
    <td style="white-space: nowrap; text-align: right">3.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4.83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render llms.txt</td>
    <td style="white-space: nowrap; text-align: right">65.91 K</td>
    <td style="white-space: nowrap; text-align: right">15.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;29.27%</td>
    <td style="white-space: nowrap; text-align: right">13.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">27.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render asyncapi.yaml</td>
    <td style="white-space: nowrap; text-align: right">14.96 K</td>
    <td style="white-space: nowrap; text-align: right">66.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.80%</td>
    <td style="white-space: nowrap; text-align: right">67.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">108.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">answer every ownership question</td>
    <td style="white-space: nowrap; text-align: right">9.77 K</td>
    <td style="white-space: nowrap; text-align: right">102.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.45%</td>
    <td style="white-space: nowrap; text-align: right">94.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">141.21 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">project manifest.jsonld</td>
    <td style="white-space: nowrap; text-align: right">0.37 K</td>
    <td style="white-space: nowrap; text-align: right">2720.74 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.85%</td>
    <td style="white-space: nowrap; text-align: right">2631.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4642.26 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render ecosystem.ttl (Turtle)</td>
    <td style="white-space: nowrap; text-align: right">0.28 K</td>
    <td style="white-space: nowrap; text-align: right">3511.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.56%</td>
    <td style="white-space: nowrap; text-align: right">3627.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4347.72 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">generate</td>
    <td style="white-space: nowrap; text-align: right">0.0166 K</td>
    <td style="white-space: nowrap; text-align: right">60172.03 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.03%</td>
    <td style="white-space: nowrap; text-align: right">60499.19 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">83657.42 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">project openapi.json</td>
    <td style="white-space: nowrap;text-align: right">200.49 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render llms.txt</td>
    <td style="white-space: nowrap; text-align: right">65.91 K</td>
    <td style="white-space: nowrap; text-align: right">3.04x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render asyncapi.yaml</td>
    <td style="white-space: nowrap; text-align: right">14.96 K</td>
    <td style="white-space: nowrap; text-align: right">13.4x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">answer every ownership question</td>
    <td style="white-space: nowrap; text-align: right">9.77 K</td>
    <td style="white-space: nowrap; text-align: right">20.53x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">project manifest.jsonld</td>
    <td style="white-space: nowrap; text-align: right">0.37 K</td>
    <td style="white-space: nowrap; text-align: right">545.49x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">render ecosystem.ttl (Turtle)</td>
    <td style="white-space: nowrap; text-align: right">0.28 K</td>
    <td style="white-space: nowrap; text-align: right">704.03x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">generate</td>
    <td style="white-space: nowrap; text-align: right">0.0166 K</td>
    <td style="white-space: nowrap; text-align: right">12063.99x</td>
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
    <td style="white-space: nowrap">project openapi.json</td>
    <td style="white-space: nowrap">10.58 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">render llms.txt</td>
    <td style="white-space: nowrap">7.20 KB</td>
    <td>0.68x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">render asyncapi.yaml</td>
    <td style="white-space: nowrap">151.04 KB</td>
    <td>14.28x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">answer every ownership question</td>
    <td style="white-space: nowrap">6.54 KB</td>
    <td>0.62x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">project manifest.jsonld</td>
    <td style="white-space: nowrap">1762.59 KB</td>
    <td>166.63x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">render ecosystem.ttl (Turtle)</td>
    <td style="white-space: nowrap">2973.67 KB</td>
    <td>281.12x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">generate</td>
    <td style="white-space: nowrap">19351.08 KB</td>
    <td>1829.35x</td>
  </tr>
</table>