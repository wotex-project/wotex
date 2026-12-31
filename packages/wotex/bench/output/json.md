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
    <td style="white-space: nowrap; text-align: right">1356.47 K</td>
    <td style="white-space: nowrap; text-align: right">0.74 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;681.35%</td>
    <td style="white-space: nowrap; text-align: right">0.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">0.96 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">439.09 K</td>
    <td style="white-space: nowrap; text-align: right">2.28 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;236.31%</td>
    <td style="white-space: nowrap; text-align: right">2.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4.21 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">244.05 K</td>
    <td style="white-space: nowrap; text-align: right">4.10 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;107.40%</td>
    <td style="white-space: nowrap; text-align: right">3.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">16.63 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">1356.47 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">439.09 K</td>
    <td style="white-space: nowrap; text-align: right">3.09x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">244.05 K</td>
    <td style="white-space: nowrap; text-align: right">5.56x</td>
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
    <td style="white-space: nowrap">1.81 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">6.45 KB</td>
    <td>3.56x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">6.16 KB</td>
    <td>3.4x</td>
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
    <td style="white-space: nowrap">275</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">784</td>
    <td>2.85x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">939</td>
    <td>3.41x</td>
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
    <td style="white-space: nowrap; text-align: right">98.95 K</td>
    <td style="white-space: nowrap; text-align: right">10.11 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;27.58%</td>
    <td style="white-space: nowrap; text-align: right">9.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">14.96 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">23.67 K</td>
    <td style="white-space: nowrap; text-align: right">42.24 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;23.65%</td>
    <td style="white-space: nowrap; text-align: right">38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">70.42 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">12.32 K</td>
    <td style="white-space: nowrap; text-align: right">81.14 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.78%</td>
    <td style="white-space: nowrap; text-align: right">77.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">143.29 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">98.95 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">23.67 K</td>
    <td style="white-space: nowrap; text-align: right">4.18x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">12.32 K</td>
    <td style="white-space: nowrap; text-align: right">8.03x</td>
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
    <td style="white-space: nowrap">28.88 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">107.20 KB</td>
    <td>3.71x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">99.01 KB</td>
    <td>3.43x</td>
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
    <td style="white-space: nowrap">3.90 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">11.99 K</td>
    <td>3.07x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">14.54 K</td>
    <td>3.73x</td>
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
    <td style="white-space: nowrap; text-align: right">10.06 K</td>
    <td style="white-space: nowrap; text-align: right">99.39 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.32%</td>
    <td style="white-space: nowrap; text-align: right">97.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">124.42 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">2.02 K</td>
    <td style="white-space: nowrap; text-align: right">494.72 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.82%</td>
    <td style="white-space: nowrap; text-align: right">468.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">744.39 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">1.10 K</td>
    <td style="white-space: nowrap; text-align: right">909.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.27%</td>
    <td style="white-space: nowrap; text-align: right">885.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1317.26 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">10.06 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">2.02 K</td>
    <td style="white-space: nowrap; text-align: right">4.98x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">1.10 K</td>
    <td style="white-space: nowrap; text-align: right">9.15x</td>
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
    <td style="white-space: nowrap">281.09 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">1049.71 KB</td>
    <td>3.73x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">980.40 KB</td>
    <td>3.49x</td>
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
    <td style="white-space: nowrap">39.02 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">127.09 K</td>
    <td>3.26x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">142.99 K</td>
    <td>3.66x</td>
  </tr>
</table>