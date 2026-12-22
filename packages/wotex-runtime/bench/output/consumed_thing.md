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
    <td style="white-space: nowrap; text-align: right">48.12 K</td>
    <td style="white-space: nowrap; text-align: right">20.78 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;24.12%</td>
    <td style="white-space: nowrap; text-align: right">19.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">42.83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">44.71 K</td>
    <td style="white-space: nowrap; text-align: right">22.37 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;24.19%</td>
    <td style="white-space: nowrap; text-align: right">20.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">42.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">37.72 K</td>
    <td style="white-space: nowrap; text-align: right">26.51 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;29.41%</td>
    <td style="white-space: nowrap; text-align: right">24.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">47.25 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">18.06 K</td>
    <td style="white-space: nowrap; text-align: right">55.37 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.72%</td>
    <td style="white-space: nowrap; text-align: right">54.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">71.92 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">48.12 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">44.71 K</td>
    <td style="white-space: nowrap; text-align: right">1.08x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">37.72 K</td>
    <td style="white-space: nowrap; text-align: right">1.28x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">18.06 K</td>
    <td style="white-space: nowrap; text-align: right">2.66x</td>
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
    <td style="white-space: nowrap">34.40 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap">35.94 KB</td>
    <td>1.04x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap">45.13 KB</td>
    <td>1.31x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap">129.89 KB</td>
    <td>3.78x</td>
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
    <td style="white-space: nowrap; text-align: right">47.52 K</td>
    <td style="white-space: nowrap; text-align: right">21.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.14%</td>
    <td style="white-space: nowrap; text-align: right">19.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">44.21 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">44.62 K</td>
    <td style="white-space: nowrap; text-align: right">22.41 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;30.45%</td>
    <td style="white-space: nowrap; text-align: right">20.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">41.88 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">36.39 K</td>
    <td style="white-space: nowrap; text-align: right">27.48 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;29.76%</td>
    <td style="white-space: nowrap; text-align: right">25.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">48.76 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.11 K</td>
    <td style="white-space: nowrap; text-align: right">243.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.80%</td>
    <td style="white-space: nowrap; text-align: right">239.31 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">292.39 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">47.52 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">44.62 K</td>
    <td style="white-space: nowrap; text-align: right">1.06x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">36.39 K</td>
    <td style="white-space: nowrap; text-align: right">1.31x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">4.11 K</td>
    <td style="white-space: nowrap; text-align: right">11.55x</td>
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
    <td style="white-space: nowrap">34.45 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap">36 KB</td>
    <td>1.04x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap">47.82 KB</td>
    <td>1.39x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap">581.89 KB</td>
    <td>16.89x</td>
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
    <td style="white-space: nowrap; text-align: right">47.07 K</td>
    <td style="white-space: nowrap; text-align: right">21.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.40%</td>
    <td style="white-space: nowrap; text-align: right">19.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">38.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">44.68 K</td>
    <td style="white-space: nowrap; text-align: right">22.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;25.65%</td>
    <td style="white-space: nowrap; text-align: right">20.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">39.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">30.61 K</td>
    <td style="white-space: nowrap; text-align: right">32.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.18%</td>
    <td style="white-space: nowrap; text-align: right">30.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">41.83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.52 K</td>
    <td style="white-space: nowrap; text-align: right">1918.86 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.64%</td>
    <td style="white-space: nowrap; text-align: right">1906.48 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2091.91 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">47.07 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap; text-align: right">44.68 K</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap; text-align: right">30.61 K</td>
    <td style="white-space: nowrap; text-align: right">1.54x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap; text-align: right">0.52 K</td>
    <td style="white-space: nowrap; text-align: right">90.32x</td>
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
    <td style="white-space: nowrap">34.57 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_property</td>
    <td style="white-space: nowrap">36.09 KB</td>
    <td>1.04x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">read_multiple_properties (every Property)</td>
    <td style="white-space: nowrap">69.82 KB</td>
    <td>2.02x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">new (validates the Thing Description)</td>
    <td style="white-space: nowrap">4831.31 KB</td>
    <td>139.75x</td>
  </tr>
</table>