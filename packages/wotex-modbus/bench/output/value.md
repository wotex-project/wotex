# Typed register value conversion

`Wotex.Modbus.Value.decode/3` and `Wotex.Modbus.Value.encode/3` for a
signed 16-bit integer, an IEEE 754 single-precision value in two registers
and a double-precision value in four registers, with the default big-endian
byte and word order and with both orders swapped. Each call validates the
order options and the exact register width.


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



__Input: float32, 2 registers__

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
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap; text-align: right">18.22 M</td>
    <td style="white-space: nowrap; text-align: right">54.89 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5700.97%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">166 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap; text-align: right">12.19 M</td>
    <td style="white-space: nowrap; text-align: right">82.01 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5016.55%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">166 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.25 M</td>
    <td style="white-space: nowrap; text-align: right">108.16 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5460.02%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.22 M</td>
    <td style="white-space: nowrap; text-align: right">108.43 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3897.13%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap;text-align: right">18.22 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap; text-align: right">12.19 M</td>
    <td style="white-space: nowrap; text-align: right">1.49x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.25 M</td>
    <td style="white-space: nowrap; text-align: right">1.97x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.22 M</td>
    <td style="white-space: nowrap; text-align: right">1.98x</td>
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
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap">168 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap">208 B</td>
    <td>1.24x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap">480 B</td>
    <td>2.86x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap">520 B</td>
    <td>3.1x</td>
  </tr>
</table>



__Input: float64, 4 registers__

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
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap; text-align: right">15.13 M</td>
    <td style="white-space: nowrap; text-align: right">66.09 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7829.08%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">166 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.59 M</td>
    <td style="white-space: nowrap; text-align: right">104.28 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3738.49%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap; text-align: right">9.13 M</td>
    <td style="white-space: nowrap; text-align: right">109.54 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4238.27%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">6.91 M</td>
    <td style="white-space: nowrap; text-align: right">144.67 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2906.47%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">209 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap;text-align: right">15.13 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.59 M</td>
    <td style="white-space: nowrap; text-align: right">1.58x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap; text-align: right">9.13 M</td>
    <td style="white-space: nowrap; text-align: right">1.66x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">6.91 M</td>
    <td style="white-space: nowrap; text-align: right">2.19x</td>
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
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap">200 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap">704 B</td>
    <td>3.52x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap">336 B</td>
    <td>1.68x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap">840 B</td>
    <td>4.2x</td>
  </tr>
</table>



__Input: int16, 1 register__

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
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap; text-align: right">20.21 M</td>
    <td style="white-space: nowrap; text-align: right">49.49 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4791.27%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">166 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap; text-align: right">16.19 M</td>
    <td style="white-space: nowrap; text-align: right">61.78 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2998.44%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">12.51 M</td>
    <td style="white-space: nowrap; text-align: right">79.97 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7498.65%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.69 M</td>
    <td style="white-space: nowrap; text-align: right">103.21 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2015.33%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap;text-align: right">20.21 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap; text-align: right">16.19 M</td>
    <td style="white-space: nowrap; text-align: right">1.25x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">12.51 M</td>
    <td style="white-space: nowrap; text-align: right">1.62x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap; text-align: right">9.69 M</td>
    <td style="white-space: nowrap; text-align: right">2.09x</td>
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
    <td style="white-space: nowrap">encode big-endian</td>
    <td style="white-space: nowrap">152 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode big-endian</td>
    <td style="white-space: nowrap">152 B</td>
    <td>1.0x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode little-endian bytes and words</td>
    <td style="white-space: nowrap">352 B</td>
    <td>2.32x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">decode little-endian bytes and words</td>
    <td style="white-space: nowrap">352 B</td>
    <td>2.32x</td>
  </tr>
</table>