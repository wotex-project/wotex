# Thing Description parsing, validation and encoding

`Wotex.ThingDescription` over synthetic Thing Descriptions with one, 24 and
240 Properties plus a third as many Actions and Events, each with one Form.
Parsing includes bounded JSON admission with the default limits.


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



__Input: 1 affordance__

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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap; text-align: right">474.18 K</td>
    <td style="white-space: nowrap; text-align: right">2.11 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;250.64%</td>
    <td style="white-space: nowrap; text-align: right">1.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">3.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">314.36 K</td>
    <td style="white-space: nowrap; text-align: right">3.18 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;155.44%</td>
    <td style="white-space: nowrap; text-align: right">3.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4.54 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">35.35 K</td>
    <td style="white-space: nowrap; text-align: right">28.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.80%</td>
    <td style="white-space: nowrap; text-align: right">27.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">41.21 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">30.42 K</td>
    <td style="white-space: nowrap; text-align: right">32.87 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;17.46%</td>
    <td style="white-space: nowrap; text-align: right">32.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">46 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap;text-align: right">474.18 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">314.36 K</td>
    <td style="white-space: nowrap; text-align: right">1.51x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">35.35 K</td>
    <td style="white-space: nowrap; text-align: right">13.42x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">30.42 K</td>
    <td style="white-space: nowrap; text-align: right">15.59x</td>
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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap">8.15 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap">6.29 KB</td>
    <td>0.77x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap">67.42 KB</td>
    <td>8.27x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap">74.11 KB</td>
    <td>9.09x</td>
  </tr>
</table>



__Input: 24 affordances__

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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap; text-align: right">28.95 K</td>
    <td style="white-space: nowrap; text-align: right">34.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.52%</td>
    <td style="white-space: nowrap; text-align: right">33.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">45.21 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">18.22 K</td>
    <td style="white-space: nowrap; text-align: right">54.87 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.17%</td>
    <td style="white-space: nowrap; text-align: right">54.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">68.58 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">3.48 K</td>
    <td style="white-space: nowrap; text-align: right">287.65 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.36%</td>
    <td style="white-space: nowrap; text-align: right">284.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">364.14 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">2.79 K</td>
    <td style="white-space: nowrap; text-align: right">358.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.76%</td>
    <td style="white-space: nowrap; text-align: right">350.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">475.60 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap;text-align: right">28.95 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">18.22 K</td>
    <td style="white-space: nowrap; text-align: right">1.59x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">3.48 K</td>
    <td style="white-space: nowrap; text-align: right">8.33x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">2.79 K</td>
    <td style="white-space: nowrap; text-align: right">10.39x</td>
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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap">134.05 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap">99.11 KB</td>
    <td>0.74x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap">711.98 KB</td>
    <td>5.31x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap">814.19 KB</td>
    <td>6.07x</td>
  </tr>
</table>



__Input: 240 affordances__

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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap; text-align: right">2.39 K</td>
    <td style="white-space: nowrap; text-align: right">0.42 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.69%</td>
    <td style="white-space: nowrap; text-align: right">0.40 ms</td>
    <td style="white-space: nowrap; text-align: right">0.64 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">1.78 K</td>
    <td style="white-space: nowrap; text-align: right">0.56 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.55%</td>
    <td style="white-space: nowrap; text-align: right">0.56 ms</td>
    <td style="white-space: nowrap; text-align: right">0.74 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">0.38 K</td>
    <td style="white-space: nowrap; text-align: right">2.63 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.35%</td>
    <td style="white-space: nowrap; text-align: right">2.64 ms</td>
    <td style="white-space: nowrap; text-align: right">2.89 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">0.33 K</td>
    <td style="white-space: nowrap; text-align: right">3.00 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.37%</td>
    <td style="white-space: nowrap; text-align: right">2.99 ms</td>
    <td style="white-space: nowrap; text-align: right">3.32 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap;text-align: right">2.39 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap; text-align: right">1.78 K</td>
    <td style="white-space: nowrap; text-align: right">1.34x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap; text-align: right">0.38 K</td>
    <td style="white-space: nowrap; text-align: right">6.27x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap; text-align: right">0.33 K</td>
    <td style="white-space: nowrap; text-align: right">7.16x</td>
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
    <td style="white-space: nowrap">encode canonical</td>
    <td style="white-space: nowrap">1.28 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse without validation</td>
    <td style="white-space: nowrap">0.96 MB</td>
    <td>0.75x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate</td>
    <td style="white-space: nowrap">6.56 MB</td>
    <td>5.13x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse and validate</td>
    <td style="white-space: nowrap">7.53 MB</td>
    <td>5.88x</td>
  </tr>
</table>