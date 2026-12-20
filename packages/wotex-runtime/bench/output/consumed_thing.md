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
    <td style="white-space: nowrap; text-align: right">22.84 K</td>
    <td style="white-space: nowrap; text-align: right">43.78 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.73%</td>
    <td style="white-space: nowrap; text-align: right">42.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">70.05 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">21.66 K</td>
    <td style="white-space: nowrap; text-align: right">46.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.79%</td>
    <td style="white-space: nowrap; text-align: right">45.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">60.29 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">18.35 K</td>
    <td style="white-space: nowrap; text-align: right">54.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.37%</td>
    <td style="white-space: nowrap; text-align: right">54.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">65.38 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">17.03 K</td>
    <td style="white-space: nowrap; text-align: right">58.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.98%</td>
    <td style="white-space: nowrap; text-align: right">58.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">71.13 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">22.84 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">21.66 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">18.35 K</td>
    <td style="white-space: nowrap; text-align: right">1.24x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">17.03 K</td>
    <td style="white-space: nowrap; text-align: right">1.34x</td>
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
    <td style="white-space: nowrap; text-align: right">22.72 K</td>
    <td style="white-space: nowrap; text-align: right">44.00 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.63%</td>
    <td style="white-space: nowrap; text-align: right">43.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">56.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">18.63 K</td>
    <td style="white-space: nowrap; text-align: right">53.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;381.02%</td>
    <td style="white-space: nowrap; text-align: right">45.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">148.48 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">16.44 K</td>
    <td style="white-space: nowrap; text-align: right">60.82 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.53%</td>
    <td style="white-space: nowrap; text-align: right">58.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">77.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.23 K</td>
    <td style="white-space: nowrap; text-align: right">236.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.43%</td>
    <td style="white-space: nowrap; text-align: right">233.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">295.04 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">22.72 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">18.63 K</td>
    <td style="white-space: nowrap; text-align: right">1.22x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">16.44 K</td>
    <td style="white-space: nowrap; text-align: right">1.38x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.23 K</td>
    <td style="white-space: nowrap; text-align: right">5.37x</td>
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
    <td style="white-space: nowrap; text-align: right">23.63 K</td>
    <td style="white-space: nowrap; text-align: right">42.32 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.57%</td>
    <td style="white-space: nowrap; text-align: right">41.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">54.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">16.06 K</td>
    <td style="white-space: nowrap; text-align: right">62.27 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;68.06%</td>
    <td style="white-space: nowrap; text-align: right">54.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">177.03 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">15.16 K</td>
    <td style="white-space: nowrap; text-align: right">65.98 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.85%</td>
    <td style="white-space: nowrap; text-align: right">65.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">74.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.57 K</td>
    <td style="white-space: nowrap; text-align: right">1754.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.10%</td>
    <td style="white-space: nowrap; text-align: right">1746.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1889.83 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">23.63 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">16.06 K</td>
    <td style="white-space: nowrap; text-align: right">1.47x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">15.16 K</td>
    <td style="white-space: nowrap; text-align: right">1.56x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.57 K</td>
    <td style="white-space: nowrap; text-align: right">41.46x</td>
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
    <td style="white-space: nowrap">4831.30 KB</td>
    <td>70.98x</td>
  </tr>
</table>