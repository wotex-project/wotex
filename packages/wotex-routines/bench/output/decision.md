# Arbitration and decision verification

Each program retains sixteen effects. Every other contributor has a selected
override. The last of 64 programs conflicts with the first. The batch limit
is sixteen groups. The timing includes public input and output checks.
The refusal case sets the byte limit one below the independently
encoded size of the decision, before checking the full input envelope.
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
    <td style="white-space: nowrap">4</td>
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
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap; text-align: right">4.91</td>
    <td style="white-space: nowrap; text-align: right">203.65 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;32.96%</td>
    <td style="white-space: nowrap; text-align: right">183.46 ms</td>
    <td style="white-space: nowrap; text-align: right">429.40 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">1.17</td>
    <td style="white-space: nowrap; text-align: right">857.53 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;50.45%</td>
    <td style="white-space: nowrap; text-align: right">1102.85 ms</td>
    <td style="white-space: nowrap; text-align: right">1139.52 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">0.82</td>
    <td style="white-space: nowrap; text-align: right">1219.57 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.31%</td>
    <td style="white-space: nowrap; text-align: right">1203.65 ms</td>
    <td style="white-space: nowrap; text-align: right">1430.05 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap;text-align: right">4.91</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">1.17</td>
    <td style="white-space: nowrap; text-align: right">4.21x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">0.82</td>
    <td style="white-space: nowrap; text-align: right">5.99x</td>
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
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap">71.36 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">350.53 MB</td>
    <td>4.91x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">281.24 MB</td>
    <td>3.94x</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap">9.36 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">51.94 M</td>
    <td>5.55x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">42.35 M</td>
    <td>4.53x</td>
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
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap; text-align: right">1311.13</td>
    <td style="white-space: nowrap; text-align: right">0.76 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.39%</td>
    <td style="white-space: nowrap; text-align: right">0.78 ms</td>
    <td style="white-space: nowrap; text-align: right">1.13 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">277.81</td>
    <td style="white-space: nowrap; text-align: right">3.60 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.70%</td>
    <td style="white-space: nowrap; text-align: right">3.66 ms</td>
    <td style="white-space: nowrap; text-align: right">4.48 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">231.67</td>
    <td style="white-space: nowrap; text-align: right">4.32 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.78%</td>
    <td style="white-space: nowrap; text-align: right">4.35 ms</td>
    <td style="white-space: nowrap; text-align: right">5.04 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap;text-align: right">1311.13</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">277.81</td>
    <td style="white-space: nowrap; text-align: right">4.72x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">231.67</td>
    <td style="white-space: nowrap; text-align: right">5.66x</td>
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
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap">1.11 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">4.34 MB</td>
    <td>3.89x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">5.53 MB</td>
    <td>4.97x</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap">145.03 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">644.25 K</td>
    <td>4.44x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">803.28 K</td>
    <td>5.54x</td>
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
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap; text-align: right">50.47</td>
    <td style="white-space: nowrap; text-align: right">19.81 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.64%</td>
    <td style="white-space: nowrap; text-align: right">19.53 ms</td>
    <td style="white-space: nowrap; text-align: right">25.28 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">12.32</td>
    <td style="white-space: nowrap; text-align: right">81.17 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;29.83%</td>
    <td style="white-space: nowrap; text-align: right">78.99 ms</td>
    <td style="white-space: nowrap; text-align: right">179.30 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">10.86</td>
    <td style="white-space: nowrap; text-align: right">92.11 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.92%</td>
    <td style="white-space: nowrap; text-align: right">92.12 ms</td>
    <td style="white-space: nowrap; text-align: right">114.12 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap;text-align: right">50.47</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">12.32</td>
    <td style="white-space: nowrap; text-align: right">4.1x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">10.86</td>
    <td style="white-space: nowrap; text-align: right">4.65x</td>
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
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap">17.43 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">69.21 MB</td>
    <td>3.97x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">87.87 MB</td>
    <td>5.04x</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap">2.22 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">10.26 M</td>
    <td>4.62x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">12.81 M</td>
    <td>5.77x</td>
  </tr>
</table>