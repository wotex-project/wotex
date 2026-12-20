# Register request encoding and response validation

`Wotex.Modbus.Command.new/4` admission of a write multiple holding
registers command (function 16), `Wotex.Modbus.Codec.encode/2` of the
read holding registers (function 3) and function 16 requests, and
`Wotex.Modbus.Codec.decode/1` and `Wotex.Modbus.Codec.response/3` of the
function 3 response ADU, over one, 16 and 123 registers. 123 is the
function 16 quantity limit. Response validation includes command
revalidation, transaction and Unit Identifier correlation and the byte
count check.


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



__Input: 1 register__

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
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap; text-align: right">33.57 M</td>
    <td style="white-space: nowrap; text-align: right">29.79 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1672.23%</td>
    <td style="white-space: nowrap; text-align: right">29.10 ns</td>
    <td style="white-space: nowrap; text-align: right">45.80 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">17.49 M</td>
    <td style="white-space: nowrap; text-align: right">57.17 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8368.56%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">84 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap; text-align: right">8.69 M</td>
    <td style="white-space: nowrap; text-align: right">115.02 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3695.80%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">7.77 M</td>
    <td style="white-space: nowrap; text-align: right">128.78 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3334.08%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">6.68 M</td>
    <td style="white-space: nowrap; text-align: right">149.80 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;2985.98%</td>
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
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap;text-align: right">33.57 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">17.49 M</td>
    <td style="white-space: nowrap; text-align: right">1.92x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap; text-align: right">8.69 M</td>
    <td style="white-space: nowrap; text-align: right">3.86x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">7.77 M</td>
    <td style="white-space: nowrap; text-align: right">4.32x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">6.68 M</td>
    <td style="white-space: nowrap; text-align: right">5.03x</td>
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
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap">144 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap">184 B</td>
    <td>1.28x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap">680 B</td>
    <td>4.72x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap">680 B</td>
    <td>4.72x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap">792 B</td>
    <td>5.5x</td>
  </tr>
</table>



__Input: 123 registers__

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
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap; text-align: right">40.10 M</td>
    <td style="white-space: nowrap; text-align: right">24.94 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;39.84%</td>
    <td style="white-space: nowrap; text-align: right">24.17 ns</td>
    <td style="white-space: nowrap; text-align: right">35.84 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap; text-align: right">8.87 M</td>
    <td style="white-space: nowrap; text-align: right">112.70 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5046.05%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">2.17 M</td>
    <td style="white-space: nowrap; text-align: right">459.96 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1277.75%</td>
    <td style="white-space: nowrap; text-align: right">417 ns</td>
    <td style="white-space: nowrap; text-align: right">542 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">1.33 M</td>
    <td style="white-space: nowrap; text-align: right">754.25 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;772.61%</td>
    <td style="white-space: nowrap; text-align: right">708 ns</td>
    <td style="white-space: nowrap; text-align: right">917 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">0.45 M</td>
    <td style="white-space: nowrap; text-align: right">2230.55 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;323.96%</td>
    <td style="white-space: nowrap; text-align: right">2000 ns</td>
    <td style="white-space: nowrap; text-align: right">3750 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap;text-align: right">40.10 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap; text-align: right">8.87 M</td>
    <td style="white-space: nowrap; text-align: right">4.52x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">2.17 M</td>
    <td style="white-space: nowrap; text-align: right">18.44x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">1.33 M</td>
    <td style="white-space: nowrap; text-align: right">30.24x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">0.45 M</td>
    <td style="white-space: nowrap; text-align: right">89.44x</td>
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
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap">160 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap">360 B</td>
    <td>2.25x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap">184 B</td>
    <td>1.15x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap">2312 B</td>
    <td>14.45x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap">5464 B</td>
    <td>34.15x</td>
  </tr>
</table>



__Input: 16 registers__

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
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap; text-align: right">35.92 M</td>
    <td style="white-space: nowrap; text-align: right">27.84 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.92%</td>
    <td style="white-space: nowrap; text-align: right">27.09 ns</td>
    <td style="white-space: nowrap; text-align: right">40.42 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">10.50 M</td>
    <td style="white-space: nowrap; text-align: right">95.28 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4908.99%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">167 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap; text-align: right">8.73 M</td>
    <td style="white-space: nowrap; text-align: right">114.60 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4007.90%</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">8.09 M</td>
    <td style="white-space: nowrap; text-align: right">123.61 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3516.08%</td>
    <td style="white-space: nowrap; text-align: right">84 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">2.99 M</td>
    <td style="white-space: nowrap; text-align: right">333.91 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1252.34%</td>
    <td style="white-space: nowrap; text-align: right">292 ns</td>
    <td style="white-space: nowrap; text-align: right">458 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap;text-align: right">35.92 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap; text-align: right">10.50 M</td>
    <td style="white-space: nowrap; text-align: right">3.42x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap; text-align: right">8.73 M</td>
    <td style="white-space: nowrap; text-align: right">4.12x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap; text-align: right">8.09 M</td>
    <td style="white-space: nowrap; text-align: right">4.44x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap; text-align: right">2.99 M</td>
    <td style="white-space: nowrap; text-align: right">11.99x</td>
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
    <td style="white-space: nowrap">decode response ADU</td>
    <td style="white-space: nowrap">176 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">admit write command</td>
    <td style="white-space: nowrap">184 B</td>
    <td>1.05x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode read request</td>
    <td style="white-space: nowrap">680 B</td>
    <td>3.86x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate read response</td>
    <td style="white-space: nowrap">920 B</td>
    <td>5.23x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode write request</td>
    <td style="white-space: nowrap">1480 B</td>
    <td>8.41x</td>
  </tr>
</table>