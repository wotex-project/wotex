# Wotex Zigbee protocol microbenchmarks

Pure framing, ZDO response decoding, ZCL request encoding and AF request validation on the development host; no serial device or radio.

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
    <td style="white-space: nowrap; text-align: right">22.08 M</td>
    <td style="white-space: nowrap; text-align: right">45.29 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7239.53%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">83 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate AF data request</td>
    <td style="white-space: nowrap; text-align: right">8.10 M</td>
    <td style="white-space: nowrap; text-align: right">123.45 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4675.02%</td>
    <td style="white-space: nowrap; text-align: right">84 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode ZCL attribute read</td>
    <td style="white-space: nowrap; text-align: right">6.76 M</td>
    <td style="white-space: nowrap; text-align: right">147.97 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1791.45%</td>
    <td style="white-space: nowrap; text-align: right">79.20 ns</td>
    <td style="white-space: nowrap; text-align: right">300 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse 64-byte NCP indication</td>
    <td style="white-space: nowrap; text-align: right">1.84 M</td>
    <td style="white-space: nowrap; text-align: right">543.86 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;852.22%</td>
    <td style="white-space: nowrap; text-align: right">417 ns</td>
    <td style="white-space: nowrap; text-align: right">792 ns</td>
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
    <td style="white-space: nowrap;text-align: right">22.08 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate AF data request</td>
    <td style="white-space: nowrap; text-align: right">8.10 M</td>
    <td style="white-space: nowrap; text-align: right">2.73x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode ZCL attribute read</td>
    <td style="white-space: nowrap; text-align: right">6.76 M</td>
    <td style="white-space: nowrap; text-align: right">3.27x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse 64-byte NCP indication</td>
    <td style="white-space: nowrap; text-align: right">1.84 M</td>
    <td style="white-space: nowrap; text-align: right">12.01x</td>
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
</table>