# Four signed packed-decimal registers

Each request supplies eight bytes in little byte and word order.
The decoder normalizes a negative value or refuses negative zero.
The registered BEAM path uses one supervised worker per request.
The scripted Host starts ready and exchanges canonical frames with
a BEAM fixture. It checks each successful result against the original
registers. All samples check the returned value or refusal. Memory
measurements cover the calling process only. No native process,
network exchange, device or startup costs are measured.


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



__Input: normalized decimal__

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
    <td style="white-space: nowrap">pure decoder</td>
    <td style="white-space: nowrap; text-align: right">1364.13 K</td>
    <td style="white-space: nowrap; text-align: right">0.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;633.28%</td>
    <td style="white-space: nowrap; text-align: right">0.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.88 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.71 K</td>
    <td style="white-space: nowrap; text-align: right">584.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.07%</td>
    <td style="white-space: nowrap; text-align: right">581.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">659.70 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">scripted Host</td>
    <td style="white-space: nowrap; text-align: right">1.31 K</td>
    <td style="white-space: nowrap; text-align: right">764.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.75%</td>
    <td style="white-space: nowrap; text-align: right">763.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">824.37 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">pure decoder</td>
    <td style="white-space: nowrap;text-align: right">1364.13 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">1.71 K</td>
    <td style="white-space: nowrap; text-align: right">797.93x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">scripted Host</td>
    <td style="white-space: nowrap; text-align: right">1.31 K</td>
    <td style="white-space: nowrap; text-align: right">1043.06x</td>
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
    <td style="white-space: nowrap">pure decoder</td>
    <td style="white-space: nowrap">3.32 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap">526.33 KB</td>
    <td>158.52x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">scripted Host</td>
    <td style="white-space: nowrap">215.52 KB</td>
    <td>64.91x</td>
  </tr>
</table>



__Input: signed zero refusal__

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
    <td style="white-space: nowrap">pure decoder</td>
    <td style="white-space: nowrap; text-align: right">1494.54 K</td>
    <td style="white-space: nowrap; text-align: right">0.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;603.29%</td>
    <td style="white-space: nowrap; text-align: right">0.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.83 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">2.04 K</td>
    <td style="white-space: nowrap; text-align: right">489.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.28%</td>
    <td style="white-space: nowrap; text-align: right">483.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">575.40 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">scripted Host</td>
    <td style="white-space: nowrap; text-align: right">1.60 K</td>
    <td style="white-space: nowrap; text-align: right">624.35 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.24%</td>
    <td style="white-space: nowrap; text-align: right">621.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">699.59 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">pure decoder</td>
    <td style="white-space: nowrap;text-align: right">1494.54 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap; text-align: right">2.04 K</td>
    <td style="white-space: nowrap; text-align: right">731.78x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">scripted Host</td>
    <td style="white-space: nowrap; text-align: right">1.60 K</td>
    <td style="white-space: nowrap; text-align: right">933.12x</td>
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
    <td style="white-space: nowrap">pure decoder</td>
    <td style="white-space: nowrap">3.22 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">registered BEAM</td>
    <td style="white-space: nowrap">394.78 KB</td>
    <td>122.65x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">scripted Host</td>
    <td style="white-space: nowrap">143.76 KB</td>
    <td>44.66x</td>
  </tr>
</table>