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
    <td style="white-space: nowrap; text-align: right">0.58</td>
    <td style="white-space: nowrap; text-align: right">1.73 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;29.37%</td>
    <td style="white-space: nowrap; text-align: right">1.87 s</td>
    <td style="white-space: nowrap; text-align: right">1.97 s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.36</td>
    <td style="white-space: nowrap; text-align: right">2.77 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1.36%</td>
    <td style="white-space: nowrap; text-align: right">2.78 s</td>
    <td style="white-space: nowrap; text-align: right">2.82 s</td>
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
    <td style="white-space: nowrap;text-align: right">0.58</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.36</td>
    <td style="white-space: nowrap; text-align: right">1.61x</td>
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
    <td style="white-space: nowrap">1.01 GB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">1.49 GB</td>
    <td>1.48x</td>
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
    <td style="white-space: nowrap; text-align: right">109.91</td>
    <td style="white-space: nowrap; text-align: right">9.10 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.85%</td>
    <td style="white-space: nowrap; text-align: right">9.07 ms</td>
    <td style="white-space: nowrap; text-align: right">9.88 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">75.18</td>
    <td style="white-space: nowrap; text-align: right">13.30 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.13%</td>
    <td style="white-space: nowrap; text-align: right">13.26 ms</td>
    <td style="white-space: nowrap; text-align: right">14.58 ms</td>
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
    <td style="white-space: nowrap;text-align: right">109.91</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">75.18</td>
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
    <td style="white-space: nowrap">16.09 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">24.34 MB</td>
    <td>1.51x</td>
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
    <td style="white-space: nowrap; text-align: right">6.48</td>
    <td style="white-space: nowrap; text-align: right">154.32 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.03%</td>
    <td style="white-space: nowrap; text-align: right">153.52 ms</td>
    <td style="white-space: nowrap; text-align: right">176.82 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">4.21</td>
    <td style="white-space: nowrap; text-align: right">237.60 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.67%</td>
    <td style="white-space: nowrap; text-align: right">236.74 ms</td>
    <td style="white-space: nowrap; text-align: right">253.19 ms</td>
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
    <td style="white-space: nowrap;text-align: right">6.48</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">4.21</td>
    <td style="white-space: nowrap; text-align: right">1.54x</td>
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
    <td style="white-space: nowrap">257.03 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">386.78 MB</td>
    <td>1.5x</td>
  </tr>
</table>