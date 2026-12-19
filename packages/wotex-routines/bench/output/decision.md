# Arbitration and decision verification

Each program retains sixteen effects. Every other contributor has a selected
override. The last of 64 programs conflicts with the first. The batch limit
is sixteen groups. The timing includes public input and output checks.
Fixture construction and application effects are outside the measurement.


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
    <td style="white-space: nowrap">15 s</td>
  </tr><tr>
    <th>:parallel</th>
    <td style="white-space: nowrap">1</td>
  </tr><tr>
    <th>:warmup</th>
    <td style="white-space: nowrap">1 s</td>
  </tr>
</table>

## Statistics



__Input: 1024 retained proposals__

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
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">0.30</td>
    <td style="white-space: nowrap; text-align: right">3.35 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.45%</td>
    <td style="white-space: nowrap; text-align: right">3.27 s</td>
    <td style="white-space: nowrap; text-align: right">3.94 s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.23</td>
    <td style="white-space: nowrap; text-align: right">4.39 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.10%</td>
    <td style="white-space: nowrap; text-align: right">4.49 s</td>
    <td style="white-space: nowrap; text-align: right">4.53 s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap;text-align: right">0.30</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.23</td>
    <td style="white-space: nowrap; text-align: right">1.31x</td>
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
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">1.69 GB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">2.33 GB</td>
    <td>1.37x</td>
  </tr>
</table>



__Input: 16 retained proposals__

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
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">48.48</td>
    <td style="white-space: nowrap; text-align: right">20.63 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.48%</td>
    <td style="white-space: nowrap; text-align: right">20.51 ms</td>
    <td style="white-space: nowrap; text-align: right">22.36 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">34.59</td>
    <td style="white-space: nowrap; text-align: right">28.91 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.26%</td>
    <td style="white-space: nowrap; text-align: right">28.73 ms</td>
    <td style="white-space: nowrap; text-align: right">31.30 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap;text-align: right">48.48</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">34.59</td>
    <td style="white-space: nowrap; text-align: right">1.4x</td>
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
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">26.95 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">37.92 MB</td>
    <td>1.41x</td>
  </tr>
</table>



__Input: 256 retained proposals__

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
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">2.55</td>
    <td style="white-space: nowrap; text-align: right">391.67 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.20%</td>
    <td style="white-space: nowrap; text-align: right">390.69 ms</td>
    <td style="white-space: nowrap; text-align: right">449.97 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">1.75</td>
    <td style="white-space: nowrap; text-align: right">570.03 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.20%</td>
    <td style="white-space: nowrap; text-align: right">573.81 ms</td>
    <td style="white-space: nowrap; text-align: right">640.16 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap;text-align: right">2.55</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">1.75</td>
    <td style="white-space: nowrap; text-align: right">1.46x</td>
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
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">430.38 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">603.12 MB</td>
    <td>1.4x</td>
  </tr>
</table>