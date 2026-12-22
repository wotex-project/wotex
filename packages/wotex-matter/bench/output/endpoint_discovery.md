# Matter endpoint discovery on the BEAM side

The stages of `Wotex.Matter.discover_endpoints/3` over a synthetic bridge
with 4, 16 and 32 endpoints (root, aggregator and bridged On/Off Lights).
Discovery reads the four Descriptor attributes of the root endpoint, then
of the remaining endpoints in batches of 16. `Wotex.Matter.Native.Wire.frame/1`
admits each batch's native response line under the shared IPC bounds,
`Wotex.Matter.PathResults.normalize/2` validates and orders each batch,
and `Wotex.Matter.EndpointCatalogue.new/1` validates the endpoint graph.
The last job runs the whole facade operation, including Descriptor value
conversion, against an in-process `Wotex.Matter.Client` that answers from
prepared reports; no controller, process or network is involved.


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



__Input: 16 endpoints__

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
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap; text-align: right">147.58 K</td>
    <td style="white-space: nowrap; text-align: right">6.78 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;46.25%</td>
    <td style="white-space: nowrap; text-align: right">6.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">15.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap; text-align: right">4.91 K</td>
    <td style="white-space: nowrap; text-align: right">203.86 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.58%</td>
    <td style="white-space: nowrap; text-align: right">196.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">352.53 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap; text-align: right">2.76 K</td>
    <td style="white-space: nowrap; text-align: right">362.91 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.52%</td>
    <td style="white-space: nowrap; text-align: right">348.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">589.85 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap; text-align: right">2.03 K</td>
    <td style="white-space: nowrap; text-align: right">492.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.70%</td>
    <td style="white-space: nowrap; text-align: right">465.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">733.96 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap;text-align: right">147.58 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap; text-align: right">4.91 K</td>
    <td style="white-space: nowrap; text-align: right">30.09x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap; text-align: right">2.76 K</td>
    <td style="white-space: nowrap; text-align: right">53.56x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap; text-align: right">2.03 K</td>
    <td style="white-space: nowrap; text-align: right">72.66x</td>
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
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap">0.0517 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap">0.84 MB</td>
    <td>16.18x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap">1.63 MB</td>
    <td>31.47x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap">1.23 MB</td>
    <td>23.81x</td>
  </tr>
</table>



__Input: 32 endpoints__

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
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap; text-align: right">64.17 K</td>
    <td style="white-space: nowrap; text-align: right">15.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.87%</td>
    <td style="white-space: nowrap; text-align: right">14.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">22.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap; text-align: right">2.41 K</td>
    <td style="white-space: nowrap; text-align: right">414.24 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.33%</td>
    <td style="white-space: nowrap; text-align: right">397.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">655.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap; text-align: right">1.19 K</td>
    <td style="white-space: nowrap; text-align: right">838.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.71%</td>
    <td style="white-space: nowrap; text-align: right">821.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1123.04 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap; text-align: right">1.02 K</td>
    <td style="white-space: nowrap; text-align: right">983.01 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.02%</td>
    <td style="white-space: nowrap; text-align: right">959.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1274.66 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap;text-align: right">64.17 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap; text-align: right">2.41 K</td>
    <td style="white-space: nowrap; text-align: right">26.58x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap; text-align: right">1.19 K</td>
    <td style="white-space: nowrap; text-align: right">53.8x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap; text-align: right">1.02 K</td>
    <td style="white-space: nowrap; text-align: right">63.08x</td>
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
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap">0.117 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap">1.70 MB</td>
    <td>14.55x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap">3.69 MB</td>
    <td>31.55x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap">2.49 MB</td>
    <td>21.28x</td>
  </tr>
</table>



__Input: 4 endpoints__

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
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap; text-align: right">565.59 K</td>
    <td style="white-space: nowrap; text-align: right">1.77 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;508.89%</td>
    <td style="white-space: nowrap; text-align: right">1.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap; text-align: right">23.63 K</td>
    <td style="white-space: nowrap; text-align: right">42.32 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.34%</td>
    <td style="white-space: nowrap; text-align: right">40.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">59.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap; text-align: right">14.17 K</td>
    <td style="white-space: nowrap; text-align: right">70.55 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;70.35%</td>
    <td style="white-space: nowrap; text-align: right">67.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">98.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap; text-align: right">10.01 K</td>
    <td style="white-space: nowrap; text-align: right">99.89 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.17%</td>
    <td style="white-space: nowrap; text-align: right">95.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">152.22 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap;text-align: right">565.59 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap; text-align: right">23.63 K</td>
    <td style="white-space: nowrap; text-align: right">23.93x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap; text-align: right">14.17 K</td>
    <td style="white-space: nowrap; text-align: right">39.91x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap; text-align: right">10.01 K</td>
    <td style="white-space: nowrap; text-align: right">56.5x</td>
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
    <td style="white-space: nowrap">build endpoint catalogue</td>
    <td style="white-space: nowrap">11.21 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">normalize batch-read results</td>
    <td style="white-space: nowrap">189.88 KB</td>
    <td>16.94x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">discover endpoints through an in-process client</td>
    <td style="white-space: nowrap">344.91 KB</td>
    <td>30.77x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit native response frames</td>
    <td style="white-space: nowrap">300.09 KB</td>
    <td>26.77x</td>
  </tr>
</table>