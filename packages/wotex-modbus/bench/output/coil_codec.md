# Coil bit packing and response validation

`Wotex.Modbus.Command.new/4` admission and `Wotex.Modbus.Codec.encode/2`
of a write multiple coils command (function 15, bit packing), and
`Wotex.Modbus.Codec.response/3` of the read coils (function 1) response,
which checks the byte count before unpacking one boolean per coil, and of
the function 15 echo, over eight, 256 and 1968 coils. 1968 is the function
15 quantity limit.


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



__Input: 1968 coils__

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
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">62.88 K</td>
    <td style="white-space: nowrap; text-align: right">15.90 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.63%</td>
    <td style="white-space: nowrap; text-align: right">15.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">18.50 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">49.87 K</td>
    <td style="white-space: nowrap; text-align: right">20.05 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.97%</td>
    <td style="white-space: nowrap; text-align: right">19.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">24.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap; text-align: right">45.08 K</td>
    <td style="white-space: nowrap; text-align: right">22.18 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.36%</td>
    <td style="white-space: nowrap; text-align: right">22.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">25.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">19.63 K</td>
    <td style="white-space: nowrap; text-align: right">50.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.94%</td>
    <td style="white-space: nowrap; text-align: right">48.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">80.32 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap;text-align: right">62.88 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">49.87 K</td>
    <td style="white-space: nowrap; text-align: right">1.26x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap; text-align: right">45.08 K</td>
    <td style="white-space: nowrap; text-align: right">1.39x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">19.63 K</td>
    <td style="white-space: nowrap; text-align: right">3.2x</td>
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
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap">31.52 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap">30.93 KB</td>
    <td>0.98x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap">31.42 KB</td>
    <td>1.0x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap">368.09 KB</td>
    <td>11.68x</td>
  </tr>
</table>



__Input: 256 coils__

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
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">449.54 K</td>
    <td style="white-space: nowrap; text-align: right">2.22 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;260.26%</td>
    <td style="white-space: nowrap; text-align: right">2.17 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.67 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">352.24 K</td>
    <td style="white-space: nowrap; text-align: right">2.84 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;170.61%</td>
    <td style="white-space: nowrap; text-align: right">2.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">3.29 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap; text-align: right">308.34 K</td>
    <td style="white-space: nowrap; text-align: right">3.24 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;189.15%</td>
    <td style="white-space: nowrap; text-align: right">3.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">160.78 K</td>
    <td style="white-space: nowrap; text-align: right">6.22 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;56.26%</td>
    <td style="white-space: nowrap; text-align: right">6.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">8 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap;text-align: right">449.54 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">352.24 K</td>
    <td style="white-space: nowrap; text-align: right">1.28x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap; text-align: right">308.34 K</td>
    <td style="white-space: nowrap; text-align: right">1.46x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">160.78 K</td>
    <td style="white-space: nowrap; text-align: right">2.8x</td>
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
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap">4.77 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap">4.18 KB</td>
    <td>0.88x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap">4.67 KB</td>
    <td>0.98x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap">48.73 KB</td>
    <td>10.21x</td>
  </tr>
</table>



__Input: 8 coils__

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
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">10.31 M</td>
    <td style="white-space: nowrap; text-align: right">97.00 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4527.48%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">6.05 M</td>
    <td style="white-space: nowrap; text-align: right">165.34 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2605.48%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">250 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap; text-align: right">5.63 M</td>
    <td style="white-space: nowrap; text-align: right">177.74 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2700.31%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">292 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">2.64 M</td>
    <td style="white-space: nowrap; text-align: right">379.46 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1628.55%</td>
    <td style="white-space: nowrap; text-align: right">292 ns</td>
    <td style="white-space: nowrap; text-align: right">584 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap;text-align: right">10.31 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">6.05 M</td>
    <td style="white-space: nowrap; text-align: right">1.7x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap; text-align: right">5.63 M</td>
    <td style="white-space: nowrap; text-align: right">1.83x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">2.64 M</td>
    <td style="white-space: nowrap; text-align: right">3.91x</td>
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
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap">312 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap">896 B</td>
    <td>2.87x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate write echo</td>
    <td style="white-space: nowrap">816 B</td>
    <td>2.62x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap">2432 B</td>
    <td>7.79x</td>
  </tr>
</table>