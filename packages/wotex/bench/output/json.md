# Bounded JSON admission and canonical encoding

`Wotex.JSON.decode/2` with the default `Wotex.JSON.Limits` and
`Wotex.JSON.encode/2` over the Thing Description documents of the
Thing Description benchmark.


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
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">280.95 K</td>
    <td style="white-space: nowrap; text-align: right">3.56 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;168.80%</td>
    <td style="white-space: nowrap; text-align: right">3.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">6.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">211.44 K</td>
    <td style="white-space: nowrap; text-align: right">4.73 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;106.77%</td>
    <td style="white-space: nowrap; text-align: right">4.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">8.21 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap;text-align: right">280.95 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">211.44 K</td>
    <td style="white-space: nowrap; text-align: right">1.33x</td>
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
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">12.88 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">10.73 KB</td>
    <td>0.83x</td>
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
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">17.56 K</td>
    <td style="white-space: nowrap; text-align: right">56.93 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.40%</td>
    <td style="white-space: nowrap; text-align: right">54.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">97.55 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">12.39 K</td>
    <td style="white-space: nowrap; text-align: right">80.71 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;18.69%</td>
    <td style="white-space: nowrap; text-align: right">75.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">143.98 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap;text-align: right">17.56 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">12.39 K</td>
    <td style="white-space: nowrap; text-align: right">1.42x</td>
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
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">217.47 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">189.66 KB</td>
    <td>0.87x</td>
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
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap; text-align: right">1.49 K</td>
    <td style="white-space: nowrap; text-align: right">669.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.58%</td>
    <td style="white-space: nowrap; text-align: right">639.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">911.44 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">1.10 K</td>
    <td style="white-space: nowrap; text-align: right">911.98 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.52%</td>
    <td style="white-space: nowrap; text-align: right">871.10 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1213.39 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap;text-align: right">1.49 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap; text-align: right">1.10 K</td>
    <td style="white-space: nowrap; text-align: right">1.36x</td>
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
    <td style="white-space: nowrap">encode with sorted keys</td>
    <td style="white-space: nowrap">2.08 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode with default limits</td>
    <td style="white-space: nowrap">1.82 MB</td>
    <td>0.88x</td>
  </tr>
</table>