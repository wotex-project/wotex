# Bounded JSON admission and canonical encoding

Decode, validate and encode the documents of the Thing Description
benchmark using the default JSON limits. Native validation starts
with an existing map. Encoding includes validation.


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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap; text-align: right">1057.18 K</td>
    <td style="white-space: nowrap; text-align: right">0.95 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;618.00%</td>
    <td style="white-space: nowrap; text-align: right">0.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">307.60 K</td>
    <td style="white-space: nowrap; text-align: right">3.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;262.10%</td>
    <td style="white-space: nowrap; text-align: right">2.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">21.46 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">274.96 K</td>
    <td style="white-space: nowrap; text-align: right">3.64 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;94.06%</td>
    <td style="white-space: nowrap; text-align: right">3.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">6.04 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap;text-align: right">1057.18 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">307.60 K</td>
    <td style="white-space: nowrap; text-align: right">3.44x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">274.96 K</td>
    <td style="white-space: nowrap; text-align: right">3.84x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap">2.83 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">7.59 KB</td>
    <td>2.68x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">6.16 KB</td>
    <td>2.18x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap">398</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">903</td>
    <td>2.27x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">939</td>
    <td>2.36x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap; text-align: right">74.93 K</td>
    <td style="white-space: nowrap; text-align: right">13.35 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.69%</td>
    <td style="white-space: nowrap; text-align: right">13.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">17.79 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">20.74 K</td>
    <td style="white-space: nowrap; text-align: right">48.23 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;32.13%</td>
    <td style="white-space: nowrap; text-align: right">43 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">99.20 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">18.03 K</td>
    <td style="white-space: nowrap; text-align: right">55.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.87%</td>
    <td style="white-space: nowrap; text-align: right">54.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">76.73 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap;text-align: right">74.93 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">20.74 K</td>
    <td style="white-space: nowrap; text-align: right">3.61x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">18.03 K</td>
    <td style="white-space: nowrap; text-align: right">4.16x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap">46.23 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">124.32 KB</td>
    <td>2.69x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">99.01 KB</td>
    <td>2.14x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap">6.25 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">15.07 K</td>
    <td>2.41x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">14.54 K</td>
    <td>2.33x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap; text-align: right">7.43 K</td>
    <td style="white-space: nowrap; text-align: right">134.50 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.99%</td>
    <td style="white-space: nowrap; text-align: right">135.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">206.60 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">1.61 K</td>
    <td style="white-space: nowrap; text-align: right">622.95 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;49.54%</td>
    <td style="white-space: nowrap; text-align: right">573.27 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1281.69 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">1.14 K</td>
    <td style="white-space: nowrap; text-align: right">874.49 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;30.45%</td>
    <td style="white-space: nowrap; text-align: right">861.19 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1273.64 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap;text-align: right">7.43 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">1.61 K</td>
    <td style="white-space: nowrap; text-align: right">4.63x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">1.14 K</td>
    <td style="white-space: nowrap; text-align: right">6.5x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap">447.23 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">1223.85 KB</td>
    <td>2.74x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">980.40 KB</td>
    <td>2.19x</td>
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
    <td style="white-space: nowrap">validate native values</td>
    <td style="white-space: nowrap">62.41 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">150.22 K</td>
    <td>2.41x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">142.99 K</td>
    <td>2.29x</td>
  </tr>
</table>