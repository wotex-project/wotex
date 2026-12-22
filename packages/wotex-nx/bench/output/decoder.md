# Decoding numerical output into inert values

`Wotex.Nx.Decoder.decode/3` of an `f32` tensor on the default
`Nx.BinaryBackend` into an inert `Wotex.Nx.Prediction` or
`Wotex.Nx.Observation`, for a scalar `number` DataSchema and fixed-size
arrays of 16 and 256 numbers. Decoding rechecks the `Wotex.Nx.OutputSchema`,
the tensor shape and dtype, reads the tensor back to host values and
validates them against the DataSchema before building the value.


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



__Input: 16-step forecast__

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
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap; text-align: right">85.62 K</td>
    <td style="white-space: nowrap; text-align: right">11.68 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;22.75%</td>
    <td style="white-space: nowrap; text-align: right">11 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">21.17 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap; text-align: right">82.35 K</td>
    <td style="white-space: nowrap; text-align: right">12.14 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;41.15%</td>
    <td style="white-space: nowrap; text-align: right">11.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">20.58 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap;text-align: right">85.62 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap; text-align: right">82.35 K</td>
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
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap">27.74 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap">28.66 KB</td>
    <td>1.03x</td>
  </tr>
</table>



__Input: 256-step forecast__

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
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap; text-align: right">25.17 K</td>
    <td style="white-space: nowrap; text-align: right">39.74 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.02%</td>
    <td style="white-space: nowrap; text-align: right">38.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">52.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap; text-align: right">24.73 K</td>
    <td style="white-space: nowrap; text-align: right">40.43 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.36%</td>
    <td style="white-space: nowrap; text-align: right">39.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">50.68 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap;text-align: right">25.17 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap; text-align: right">24.73 K</td>
    <td style="white-space: nowrap; text-align: right">1.02x</td>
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
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap">133.88 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap">134.80 KB</td>
    <td>1.01x</td>
  </tr>
</table>



__Input: scalar__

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
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap; text-align: right">154.53 K</td>
    <td style="white-space: nowrap; text-align: right">6.47 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;80.45%</td>
    <td style="white-space: nowrap; text-align: right">5.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">21.50 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap; text-align: right">142.60 K</td>
    <td style="white-space: nowrap; text-align: right">7.01 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;86.56%</td>
    <td style="white-space: nowrap; text-align: right">6.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">20.67 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap;text-align: right">154.53 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap; text-align: right">142.60 K</td>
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
    <td style="white-space: nowrap">decode :prediction</td>
    <td style="white-space: nowrap">13.34 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode :observation</td>
    <td style="white-space: nowrap">14.25 KB</td>
    <td>1.07x</td>
  </tr>
</table>