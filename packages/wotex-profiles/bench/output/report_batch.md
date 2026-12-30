# Interpret a set of measurements

Each channel has one signed integer report. Both paths use the same
projection and check each report and proposal. A batch checks the
projection once and also bounds both lists. Setup and the comparison
of complete outputs run before timing.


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
    <td style="white-space: nowrap">2</td>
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



__Input: 1 report__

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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap; text-align: right">1.94 K</td>
    <td style="white-space: nowrap; text-align: right">516.53 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.19%</td>
    <td style="white-space: nowrap; text-align: right">479.58 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">714.30 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">1.83 K</td>
    <td style="white-space: nowrap; text-align: right">546.48 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;25.77%</td>
    <td style="white-space: nowrap; text-align: right">481.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1038.50 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap;text-align: right">1.94 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">1.83 K</td>
    <td style="white-space: nowrap; text-align: right">1.06x</td>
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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">829.98 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">783.25 KB</td>
    <td>0.94x</td>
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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">109.20 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">103.95 K</td>
    <td>0.95x</td>
  </tr>
</table>


__Input: 32 reports__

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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap; text-align: right">150.20</td>
    <td style="white-space: nowrap; text-align: right">6.66 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.57%</td>
    <td style="white-space: nowrap; text-align: right">6.63 ms</td>
    <td style="white-space: nowrap; text-align: right">7.49 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">8.93</td>
    <td style="white-space: nowrap; text-align: right">112.00 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.49%</td>
    <td style="white-space: nowrap; text-align: right">102.27 ms</td>
    <td style="white-space: nowrap; text-align: right">141.84 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap;text-align: right">150.20</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">8.93</td>
    <td style="white-space: nowrap; text-align: right">16.82x</td>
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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">9.95 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">189.57 MB</td>
    <td>19.04x</td>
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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">1.35 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">24.79 M</td>
    <td>18.34x</td>
  </tr>
</table>


__Input: 8 reports__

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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap; text-align: right">452.13</td>
    <td style="white-space: nowrap; text-align: right">2.21 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;44.78%</td>
    <td style="white-space: nowrap; text-align: right">2.22 ms</td>
    <td style="white-space: nowrap; text-align: right">4.52 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">89.53</td>
    <td style="white-space: nowrap; text-align: right">11.17 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;26.28%</td>
    <td style="white-space: nowrap; text-align: right">11.73 ms</td>
    <td style="white-space: nowrap; text-align: right">20.22 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap;text-align: right">452.13</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">89.53</td>
    <td style="white-space: nowrap; text-align: right">5.05x</td>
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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">2.87 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">15.44 MB</td>
    <td>5.38x</td>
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
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">0.39 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">2.05 M</td>
    <td>5.26x</td>
  </tr>
</table>