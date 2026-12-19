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
    <td style="white-space: nowrap; text-align: right">23.65 K</td>
    <td style="white-space: nowrap; text-align: right">42.28 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.90%</td>
    <td style="white-space: nowrap; text-align: right">41.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">54.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">22.47 K</td>
    <td style="white-space: nowrap; text-align: right">44.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.13%</td>
    <td style="white-space: nowrap; text-align: right">44.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">55.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">19.51 K</td>
    <td style="white-space: nowrap; text-align: right">51.26 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.77%</td>
    <td style="white-space: nowrap; text-align: right">51.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">64.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">17.75 K</td>
    <td style="white-space: nowrap; text-align: right">56.35 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.50%</td>
    <td style="white-space: nowrap; text-align: right">56.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">70.25 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">23.65 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">22.47 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">19.51 K</td>
    <td style="white-space: nowrap; text-align: right">1.21x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">17.75 K</td>
    <td style="white-space: nowrap; text-align: right">1.33x</td>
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
    <td style="white-space: nowrap; text-align: right">23.97 K</td>
    <td style="white-space: nowrap; text-align: right">41.72 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.70%</td>
    <td style="white-space: nowrap; text-align: right">40.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">53.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">22.91 K</td>
    <td style="white-space: nowrap; text-align: right">43.66 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.50%</td>
    <td style="white-space: nowrap; text-align: right">43.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">55.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">17.81 K</td>
    <td style="white-space: nowrap; text-align: right">56.15 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.48%</td>
    <td style="white-space: nowrap; text-align: right">56.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">70.88 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.40 K</td>
    <td style="white-space: nowrap; text-align: right">227.18 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.85%</td>
    <td style="white-space: nowrap; text-align: right">224.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">275.18 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">23.97 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">22.91 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">17.81 K</td>
    <td style="white-space: nowrap; text-align: right">1.35x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.40 K</td>
    <td style="white-space: nowrap; text-align: right">5.45x</td>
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
    <td style="white-space: nowrap; text-align: right">23.99 K</td>
    <td style="white-space: nowrap; text-align: right">41.68 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.10%</td>
    <td style="white-space: nowrap; text-align: right">40.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">53.30 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">23.34 K</td>
    <td style="white-space: nowrap; text-align: right">42.84 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.85%</td>
    <td style="white-space: nowrap; text-align: right">41.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">54.94 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">16.04 K</td>
    <td style="white-space: nowrap; text-align: right">62.36 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.86%</td>
    <td style="white-space: nowrap; text-align: right">62.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">77.68 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.57 K</td>
    <td style="white-space: nowrap; text-align: right">1744.32 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.27%</td>
    <td style="white-space: nowrap; text-align: right">1746.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1893.11 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">23.99 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">23.34 K</td>
    <td style="white-space: nowrap; text-align: right">1.03x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">16.04 K</td>
    <td style="white-space: nowrap; text-align: right">1.5x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.57 K</td>
    <td style="white-space: nowrap; text-align: right">41.85x</td>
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
    <td style="white-space: nowrap">4831.32 KB</td>
    <td>70.98x</td>
  </tr>
</table>