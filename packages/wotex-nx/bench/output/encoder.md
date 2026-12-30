# Row encoding into a lazy Nx batch

`Wotex.Nx.Encoder.encode/3` over 32 rows of 4 features, 128 rows of 16
features and 512 rows of 64 features, each a scalar `number` Property in
degrees Celsius with a `{:fill, 0.0}` missing-value policy and matching
units, so no unit converter runs. Encoding validates every row and value,
then builds feature columns, masks and quality codes on the default
`Nx.BinaryBackend`. The benchmark leaves the `Nx.Batch` lazy.
The second job leaves every fourth cell empty so the fill path supplies it.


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



__Input: 16 features x 128 rows__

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
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">679.66</td>
    <td style="white-space: nowrap; text-align: right">1.47 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.09%</td>
    <td style="white-space: nowrap; text-align: right">1.43 ms</td>
    <td style="white-space: nowrap; text-align: right">2.08 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap; text-align: right">627.13</td>
    <td style="white-space: nowrap; text-align: right">1.59 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.91%</td>
    <td style="white-space: nowrap; text-align: right">1.57 ms</td>
    <td style="white-space: nowrap; text-align: right">2.12 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap;text-align: right">679.66</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap; text-align: right">627.13</td>
    <td style="white-space: nowrap; text-align: right">1.08x</td>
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
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap">1.63 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap">1.62 MB</td>
    <td>0.99x</td>
  </tr>
</table>



__Input: 4 features x 32 rows__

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
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap; text-align: right">9.63 K</td>
    <td style="white-space: nowrap; text-align: right">103.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.76%</td>
    <td style="white-space: nowrap; text-align: right">95.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">197.01 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">9.61 K</td>
    <td style="white-space: nowrap; text-align: right">104.09 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.64%</td>
    <td style="white-space: nowrap; text-align: right">97.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">194.22 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap;text-align: right">9.63 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">9.61 K</td>
    <td style="white-space: nowrap; text-align: right">1.0x</td>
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
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap">150.38 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap">151.41 KB</td>
    <td>1.01x</td>
  </tr>
</table>



__Input: 64 features x 512 rows__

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
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap; text-align: right">48.90</td>
    <td style="white-space: nowrap; text-align: right">20.45 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.79%</td>
    <td style="white-space: nowrap; text-align: right">20.22 ms</td>
    <td style="white-space: nowrap; text-align: right">28.14 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">44.31</td>
    <td style="white-space: nowrap; text-align: right">22.57 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.70%</td>
    <td style="white-space: nowrap; text-align: right">22.01 ms</td>
    <td style="white-space: nowrap; text-align: right">33.38 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap;text-align: right">48.90</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">44.31</td>
    <td style="white-space: nowrap; text-align: right">1.1x</td>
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
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap">23.07 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap">23.45 MB</td>
    <td>1.02x</td>
  </tr>
</table>