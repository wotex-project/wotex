# Row encoding into a lazy Nx batch

`Wotex.Nx.Encoder.encode/3` over 32 rows of 4 features, 128 rows of 16
features and 512 rows of 64 features, each a scalar `number` Property in
degrees Celsius with a `{:fill, 0.0}` missing-value policy and matching
units, so no unit converter runs. Encoding validates every row and value,
then builds the per-row value and mask tuples and quality vectors on the
default `Nx.BinaryBackend`; the lazy `Nx.Batch` stack is not materialized.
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
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap; text-align: right">617.18</td>
    <td style="white-space: nowrap; text-align: right">1.62 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.48%</td>
    <td style="white-space: nowrap; text-align: right">1.57 ms</td>
    <td style="white-space: nowrap; text-align: right">2.34 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">593.50</td>
    <td style="white-space: nowrap; text-align: right">1.68 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.40%</td>
    <td style="white-space: nowrap; text-align: right">1.64 ms</td>
    <td style="white-space: nowrap; text-align: right">2.31 ms</td>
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
    <td style="white-space: nowrap;text-align: right">617.18</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">593.50</td>
    <td style="white-space: nowrap; text-align: right">1.04x</td>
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
    <td style="white-space: nowrap">4.23 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap">4.27 MB</td>
    <td>1.01x</td>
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
    <td style="white-space: nowrap; text-align: right">8.19 K</td>
    <td style="white-space: nowrap; text-align: right">122.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.27%</td>
    <td style="white-space: nowrap; text-align: right">119.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">210.49 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">7.61 K</td>
    <td style="white-space: nowrap; text-align: right">131.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.88%</td>
    <td style="white-space: nowrap; text-align: right">128.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">218.01 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">8.19 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">7.61 K</td>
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
    <td style="white-space: nowrap">encode (every fourth cell filled)</td>
    <td style="white-space: nowrap">350.13 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap">352.23 KB</td>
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
    <td style="white-space: nowrap; text-align: right">39.53</td>
    <td style="white-space: nowrap; text-align: right">25.30 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.55%</td>
    <td style="white-space: nowrap; text-align: right">24.53 ms</td>
    <td style="white-space: nowrap; text-align: right">35.26 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">37.55</td>
    <td style="white-space: nowrap; text-align: right">26.63 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.50%</td>
    <td style="white-space: nowrap; text-align: right">25.74 ms</td>
    <td style="white-space: nowrap; text-align: right">35.98 ms</td>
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
    <td style="white-space: nowrap;text-align: right">39.53</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap; text-align: right">37.55</td>
    <td style="white-space: nowrap; text-align: right">1.05x</td>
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
    <td style="white-space: nowrap">63.28 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode (every cell observed)</td>
    <td style="white-space: nowrap">63.84 MB</td>
    <td>1.01x</td>
  </tr>
</table>