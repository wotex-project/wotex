# Wotex Zigbee protocol microbenchmarks

Pure framing, ZDO decoding, ZCL encoding, AF requests and full route table validation on the development host without a serial device or radio.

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
    <td style="white-space: nowrap">decode ZDO active endpoints</td>
    <td style="white-space: nowrap; text-align: right">46.74 M</td>
    <td style="white-space: nowrap; text-align: right">21.40 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5013.00%</td>
    <td style="white-space: nowrap; text-align: right">16.70 ns</td>
    <td style="white-space: nowrap; text-align: right">29.20 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate AF data request</td>
    <td style="white-space: nowrap; text-align: right">7.89 M</td>
    <td style="white-space: nowrap; text-align: right">126.81 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4445.51%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode ZCL attribute read</td>
    <td style="white-space: nowrap; text-align: right">6.57 M</td>
    <td style="white-space: nowrap; text-align: right">152.23 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1703.06%</td>
    <td style="white-space: nowrap; text-align: right">79.20 ns</td>
    <td style="white-space: nowrap; text-align: right">316.70 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse 64-byte NCP indication</td>
    <td style="white-space: nowrap; text-align: right">1.79 M</td>
    <td style="white-space: nowrap; text-align: right">558.81 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;918.57%</td>
    <td style="white-space: nowrap; text-align: right">417 ns</td>
    <td style="white-space: nowrap; text-align: right">875 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate 1024 route claims</td>
    <td style="white-space: nowrap; text-align: right">0.00496 M</td>
    <td style="white-space: nowrap; text-align: right">201707.97 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.87%</td>
    <td style="white-space: nowrap; text-align: right">196000 ns</td>
    <td style="white-space: nowrap; text-align: right">302623.12 ns</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">decode ZDO active endpoints</td>
    <td style="white-space: nowrap;text-align: right">46.74 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate AF data request</td>
    <td style="white-space: nowrap; text-align: right">7.89 M</td>
    <td style="white-space: nowrap; text-align: right">5.93x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode ZCL attribute read</td>
    <td style="white-space: nowrap; text-align: right">6.57 M</td>
    <td style="white-space: nowrap; text-align: right">7.12x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse 64-byte NCP indication</td>
    <td style="white-space: nowrap; text-align: right">1.79 M</td>
    <td style="white-space: nowrap; text-align: right">26.12x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate 1024 route claims</td>
    <td style="white-space: nowrap; text-align: right">0.00496 M</td>
    <td style="white-space: nowrap; text-align: right">9427.62x</td>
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
    <td style="white-space: nowrap">decode ZDO active endpoints</td>
    <td style="white-space: nowrap">192 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate AF data request</td>
    <td style="white-space: nowrap">64 B</td>
    <td>0.33x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">encode ZCL attribute read</td>
    <td style="white-space: nowrap">256 B</td>
    <td>1.33x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">parse 64-byte NCP indication</td>
    <td style="white-space: nowrap">1480 B</td>
    <td>7.71x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate 1024 route claims</td>
    <td style="white-space: nowrap">397488 B</td>
    <td>2070.25x</td>
  </tr>
</table>