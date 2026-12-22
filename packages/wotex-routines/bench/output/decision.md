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
    <td style="white-space: nowrap">5 s</td>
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
    <td style="white-space: nowrap; text-align: right">1.22</td>
    <td style="white-space: nowrap; text-align: right">0.82 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.46%</td>
    <td style="white-space: nowrap; text-align: right">0.84 s</td>
    <td style="white-space: nowrap; text-align: right">0.85 s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.79</td>
    <td style="white-space: nowrap; text-align: right">1.27 s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.94%</td>
    <td style="white-space: nowrap; text-align: right">1.25 s</td>
    <td style="white-space: nowrap; text-align: right">1.35 s</td>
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
    <td style="white-space: nowrap;text-align: right">1.22</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.79</td>
    <td style="white-space: nowrap; text-align: right">1.55x</td>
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
    <td style="white-space: nowrap">603.48 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">888.29 MB</td>
    <td>1.47x</td>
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
    <td style="white-space: nowrap; text-align: right">211.98</td>
    <td style="white-space: nowrap; text-align: right">4.72 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.30%</td>
    <td style="white-space: nowrap; text-align: right">4.72 ms</td>
    <td style="white-space: nowrap; text-align: right">5.11 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">141.49</td>
    <td style="white-space: nowrap; text-align: right">7.07 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.27%</td>
    <td style="white-space: nowrap; text-align: right">7.06 ms</td>
    <td style="white-space: nowrap; text-align: right">7.61 ms</td>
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
    <td style="white-space: nowrap;text-align: right">211.98</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">141.49</td>
    <td style="white-space: nowrap; text-align: right">1.5x</td>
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
    <td style="white-space: nowrap">9.44 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">14.23 MB</td>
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
    <td style="white-space: nowrap; text-align: right">12.11</td>
    <td style="white-space: nowrap; text-align: right">82.57 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.90%</td>
    <td style="white-space: nowrap; text-align: right">82.33 ms</td>
    <td style="white-space: nowrap; text-align: right">93.39 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">8.42</td>
    <td style="white-space: nowrap; text-align: right">118.71 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.69%</td>
    <td style="white-space: nowrap; text-align: right">117.76 ms</td>
    <td style="white-space: nowrap; text-align: right">133.20 ms</td>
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
    <td style="white-space: nowrap;text-align: right">12.11</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">8.42</td>
    <td style="white-space: nowrap; text-align: right">1.44x</td>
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
    <td style="white-space: nowrap">150.54 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">225.79 MB</td>
    <td>1.5x</td>
  </tr>
</table>