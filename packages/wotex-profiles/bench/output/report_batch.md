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
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">2.07 K</td>
    <td style="white-space: nowrap; text-align: right">482.59 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;25.31%</td>
    <td style="white-space: nowrap; text-align: right">431.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">908.70 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap; text-align: right">1.63 K</td>
    <td style="white-space: nowrap; text-align: right">612.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;26.62%</td>
    <td style="white-space: nowrap; text-align: right">596.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1062.95 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap;text-align: right">2.07 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap; text-align: right">1.63 K</td>
    <td style="white-space: nowrap; text-align: right">1.27x</td>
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
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">704.35 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">751.21 KB</td>
    <td>1.07x</td>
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
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">93.58 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">one ordered batch</td>
    <td style="white-space: nowrap">98.86 K</td>
    <td>1.06x</td>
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
    <td style="white-space: nowrap; text-align: right">158.18</td>
    <td style="white-space: nowrap; text-align: right">6.32 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.76%</td>
    <td style="white-space: nowrap; text-align: right">6.21 ms</td>
    <td style="white-space: nowrap; text-align: right">8.06 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">9.07</td>
    <td style="white-space: nowrap; text-align: right">110.30 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.29%</td>
    <td style="white-space: nowrap; text-align: right">109.77 ms</td>
    <td style="white-space: nowrap; text-align: right">122.96 ms</td>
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
    <td style="white-space: nowrap;text-align: right">158.18</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">9.07</td>
    <td style="white-space: nowrap; text-align: right">17.45x</td>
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
    <td style="white-space: nowrap">9.88 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">187.15 MB</td>
    <td>18.95x</td>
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
    <td style="white-space: nowrap">1.34 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">24.52 M</td>
    <td>18.29x</td>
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
    <td style="white-space: nowrap; text-align: right">555.25</td>
    <td style="white-space: nowrap; text-align: right">1.80 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.49%</td>
    <td style="white-space: nowrap; text-align: right">1.77 ms</td>
    <td style="white-space: nowrap; text-align: right">2.43 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">96.39</td>
    <td style="white-space: nowrap; text-align: right">10.37 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;21.01%</td>
    <td style="white-space: nowrap; text-align: right">9.35 ms</td>
    <td style="white-space: nowrap; text-align: right">18.42 ms</td>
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
    <td style="white-space: nowrap;text-align: right">555.25</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap; text-align: right">96.39</td>
    <td style="white-space: nowrap; text-align: right">5.76x</td>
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
    <td style="white-space: nowrap">2.80 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">14.82 MB</td>
    <td>5.3x</td>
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
    <td style="white-space: nowrap">0.38 M</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">individual calls</td>
    <td style="white-space: nowrap">1.96 M</td>
    <td>5.17x</td>
  </tr>
</table>