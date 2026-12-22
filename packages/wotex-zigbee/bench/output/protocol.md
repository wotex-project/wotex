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
    <td style="white-space: nowrap; text-align: right">10.36 M</td>
    <td style="white-space: nowrap; text-align: right">96.50 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8436.14%</td>
    <td style="white-space: nowrap; text-align: right">42 ns</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate AF data request</td>
    <td style="white-space: nowrap; text-align: right">7.49 M</td>
    <td style="white-space: nowrap; text-align: right">133.45 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5091.75%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode ZCL attribute read</td>
    <td style="white-space: nowrap; text-align: right">4.09 M</td>
    <td style="white-space: nowrap; text-align: right">244.34 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5726.35%</td>
    <td style="white-space: nowrap; text-align: right">125 ns</td>
    <td style="white-space: nowrap; text-align: right">292 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse 64-byte NCP indication</td>
    <td style="white-space: nowrap; text-align: right">2.96 M</td>
    <td style="white-space: nowrap; text-align: right">337.61 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3702.50%</td>
    <td style="white-space: nowrap; text-align: right">208 ns</td>
    <td style="white-space: nowrap; text-align: right">417 ns</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate 1024 route claims</td>
    <td style="white-space: nowrap; text-align: right">0.00431 M</td>
    <td style="white-space: nowrap; text-align: right">231757.99 ns</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.86%</td>
    <td style="white-space: nowrap; text-align: right">223166.50 ns</td>
    <td style="white-space: nowrap; text-align: right">388557.50 ns</td>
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
    <td style="white-space: nowrap;text-align: right">10.36 M</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate AF data request</td>
    <td style="white-space: nowrap; text-align: right">7.49 M</td>
    <td style="white-space: nowrap; text-align: right">1.38x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">encode ZCL attribute read</td>
    <td style="white-space: nowrap; text-align: right">4.09 M</td>
    <td style="white-space: nowrap; text-align: right">2.53x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">parse 64-byte NCP indication</td>
    <td style="white-space: nowrap; text-align: right">2.96 M</td>
    <td style="white-space: nowrap; text-align: right">3.5x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate 1024 route claims</td>
    <td style="white-space: nowrap; text-align: right">0.00431 M</td>
    <td style="white-space: nowrap; text-align: right">2401.65x</td>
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
    <td style="white-space: nowrap">464 B</td>
    <td>2.42x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate 1024 route claims</td>
    <td style="white-space: nowrap">397488 B</td>
    <td>2070.25x</td>
  </tr>
</table>