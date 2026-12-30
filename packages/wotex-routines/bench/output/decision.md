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
    <td style="white-space: nowrap">refuse one byte over budget</td>
    <td style="white-space: nowrap; text-align: right">5.28</td>
    <td style="white-space: nowrap; text-align: right">189.30 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2.22%</td>
    <td style="white-space: nowrap; text-align: right">188.17 ms</td>
    <td style="white-space: nowrap; text-align: right">198.76 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">1.18</td>
    <td style="white-space: nowrap; text-align: right">846.03 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;32.36%</td>
    <td style="white-space: nowrap; text-align: right">945.22 ms</td>
    <td style="white-space: nowrap; text-align: right">969.39 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.93</td>
    <td style="white-space: nowrap; text-align: right">1072.92 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;43.57%</td>
    <td style="white-space: nowrap; text-align: right">1275.49 ms</td>
    <td style="white-space: nowrap; text-align: right">1301.30 ms</td>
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
    <td style="white-space: nowrap;text-align: right">5.28</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">1.18</td>
    <td style="white-space: nowrap; text-align: right">4.47x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">0.93</td>
    <td style="white-space: nowrap; text-align: right">5.67x</td>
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
    <td style="white-space: nowrap">78.47 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">310.14 MB</td>
    <td>3.95x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">422.78 MB</td>
    <td>5.39x</td>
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
    <td style="white-space: nowrap">9.22 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">41.85 M</td>
    <td>4.54x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">56.76 M</td>
    <td>6.16x</td>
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
    <td style="white-space: nowrap; text-align: right">1311.32</td>
    <td style="white-space: nowrap; text-align: right">0.76 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.16%</td>
    <td style="white-space: nowrap; text-align: right">0.73 ms</td>
    <td style="white-space: nowrap; text-align: right">1.23 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">312.65</td>
    <td style="white-space: nowrap; text-align: right">3.20 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.42%</td>
    <td style="white-space: nowrap; text-align: right">3.14 ms</td>
    <td style="white-space: nowrap; text-align: right">3.90 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">214.41</td>
    <td style="white-space: nowrap; text-align: right">4.66 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.72%</td>
    <td style="white-space: nowrap; text-align: right">4.62 ms</td>
    <td style="white-space: nowrap; text-align: right">5.60 ms</td>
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
    <td style="white-space: nowrap;text-align: right">1311.32</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">312.65</td>
    <td style="white-space: nowrap; text-align: right">4.19x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">214.41</td>
    <td style="white-space: nowrap; text-align: right">6.12x</td>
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
    <td style="white-space: nowrap">1.23 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">4.80 MB</td>
    <td>3.91x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">6.69 MB</td>
    <td>5.44x</td>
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
    <td style="white-space: nowrap">143.19 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">635.10 K</td>
    <td>4.44x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">874.55 K</td>
    <td>6.11x</td>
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
    <td style="white-space: nowrap; text-align: right">73.00</td>
    <td style="white-space: nowrap; text-align: right">13.70 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.64%</td>
    <td style="white-space: nowrap; text-align: right">13.40 ms</td>
    <td style="white-space: nowrap; text-align: right">18.82 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">13.55</td>
    <td style="white-space: nowrap; text-align: right">73.78 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.89%</td>
    <td style="white-space: nowrap; text-align: right">74.74 ms</td>
    <td style="white-space: nowrap; text-align: right">90.42 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">9.52</td>
    <td style="white-space: nowrap; text-align: right">105.05 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.62%</td>
    <td style="white-space: nowrap; text-align: right">106.83 ms</td>
    <td style="white-space: nowrap; text-align: right">130.57 ms</td>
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
    <td style="white-space: nowrap;text-align: right">73.00</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap; text-align: right">13.55</td>
    <td style="white-space: nowrap; text-align: right">5.39x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap; text-align: right">9.52</td>
    <td style="white-space: nowrap; text-align: right">7.67x</td>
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
    <td style="white-space: nowrap">19.21 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">76.55 MB</td>
    <td>3.98x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">106.10 MB</td>
    <td>5.52x</td>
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
    <td style="white-space: nowrap">2.20 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">arbitrate</td>
    <td style="white-space: nowrap">10.15 M</td>
    <td>4.62x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">verify decision</td>
    <td style="white-space: nowrap">13.95 M</td>
    <td>6.35x</td>
  </tr>
</table>