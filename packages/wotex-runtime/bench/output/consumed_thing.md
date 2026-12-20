# ConsumedThing construction and short operations

`Wotex.Runtime.ConsumedThing` over synthetic Thing Descriptions with one, 24
and 240 Properties, one Action and one Event, each with a single relative
`https` Form. Construction includes Thing Description validation. The short
operations run the full caller-side path (Form and binding-profile selection
against two profiles, request construction, credential resolution, port
isolation, the `[:wotex, :runtime, :request]` telemetry span and Result
validation) through an in-process transport that answers at once, so no
protocol exchange is measured.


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



__Input: 1 Property__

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
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap; text-align: right">22.09 K</td>
    <td style="white-space: nowrap; text-align: right">45.28 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.22%</td>
    <td style="white-space: nowrap; text-align: right">44.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">61.80 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">20.86 K</td>
    <td style="white-space: nowrap; text-align: right">47.95 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.88%</td>
    <td style="white-space: nowrap; text-align: right">46.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">65.20 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">16.75 K</td>
    <td style="white-space: nowrap; text-align: right">59.68 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.34%</td>
    <td style="white-space: nowrap; text-align: right">57.98 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">77.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">16.29 K</td>
    <td style="white-space: nowrap; text-align: right">61.37 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.23%</td>
    <td style="white-space: nowrap; text-align: right">60.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">77.25 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap;text-align: right">22.09 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">20.86 K</td>
    <td style="white-space: nowrap; text-align: right">1.06x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">16.75 K</td>
    <td style="white-space: nowrap; text-align: right">1.32x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">16.29 K</td>
    <td style="white-space: nowrap; text-align: right">1.36x</td>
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
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap">67.86 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap">71.35 KB</td>
    <td>1.05x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap">129.89 KB</td>
    <td>1.91x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap">93.10 KB</td>
    <td>1.37x</td>
  </tr>
</table>



__Input: 24 Properties__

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
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap; text-align: right">21.83 K</td>
    <td style="white-space: nowrap; text-align: right">45.80 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.83%</td>
    <td style="white-space: nowrap; text-align: right">45.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">62.03 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">20.83 K</td>
    <td style="white-space: nowrap; text-align: right">48.01 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.02%</td>
    <td style="white-space: nowrap; text-align: right">46.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">64.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">15.78 K</td>
    <td style="white-space: nowrap; text-align: right">63.37 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.49%</td>
    <td style="white-space: nowrap; text-align: right">61.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.16 K</td>
    <td style="white-space: nowrap; text-align: right">240.45 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.63%</td>
    <td style="white-space: nowrap; text-align: right">239.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">283.26 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap;text-align: right">21.83 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">20.83 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">15.78 K</td>
    <td style="white-space: nowrap; text-align: right">1.38x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.16 K</td>
    <td style="white-space: nowrap; text-align: right">5.25x</td>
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
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap">68.07 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap">71.33 KB</td>
    <td>1.05x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap">95.82 KB</td>
    <td>1.41x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap">581.89 KB</td>
    <td>8.55x</td>
  </tr>
</table>



__Input: 240 Properties__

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
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap; text-align: right">23.38 K</td>
    <td style="white-space: nowrap; text-align: right">42.78 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.28%</td>
    <td style="white-space: nowrap; text-align: right">41.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">55.63 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">20.38 K</td>
    <td style="white-space: nowrap; text-align: right">49.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.73%</td>
    <td style="white-space: nowrap; text-align: right">48 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">65.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">14.11 K</td>
    <td style="white-space: nowrap; text-align: right">70.86 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.05%</td>
    <td style="white-space: nowrap; text-align: right">71.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">87.42 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.58 K</td>
    <td style="white-space: nowrap; text-align: right">1736.91 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.93%</td>
    <td style="white-space: nowrap; text-align: right">1735.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1900.03 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap;text-align: right">23.38 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">20.38 K</td>
    <td style="white-space: nowrap; text-align: right">1.15x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">14.11 K</td>
    <td style="white-space: nowrap; text-align: right">1.66x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.58 K</td>
    <td style="white-space: nowrap; text-align: right">40.6x</td>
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
    <td style="white-space: nowrap">invoke_action</td>
    <td style="white-space: nowrap">68.07 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap">71.63 KB</td>
    <td>1.05x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap">117.76 KB</td>
    <td>1.73x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap">4831.31 KB</td>
    <td>70.98x</td>
  </tr>
</table>