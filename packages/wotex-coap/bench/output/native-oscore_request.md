# Protected unary requests through the native helper

`Wotex.CoAP.get/3` and `Wotex.CoAP.put/4` on one native OSCORE session (the helper `wotex.coap.native.build` built, under custody) against libcoap 4.3.5b's `coap-server` on loopback, built as the software lane builds its same-stack peer (the workspace's verified archive and the lane's CMake options) and started with the lane's OSCORE context and arguments, but warnings-only logging. GETs read 64 bytes, 512 bytes and 16 KiB. PUTs write 512 bytes and 16 KiB. Each call returns after the helper relays the complete, verified response to the session. Both large cases check the entire blockwise response against the original representation.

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
    <td style="white-space: nowrap">5 s</td>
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
    <td style="white-space: nowrap">GET, 512-byte representation</td>
    <td style="white-space: nowrap; text-align: right">1.68 K</td>
    <td style="white-space: nowrap; text-align: right">593.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.55%</td>
    <td style="white-space: nowrap; text-align: right">569.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">994.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">GET, 64-byte representation</td>
    <td style="white-space: nowrap; text-align: right">1.63 K</td>
    <td style="white-space: nowrap; text-align: right">614.72 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.06%</td>
    <td style="white-space: nowrap; text-align: right">596.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">969.60 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">PUT, 512-byte body</td>
    <td style="white-space: nowrap; text-align: right">1.06 K</td>
    <td style="white-space: nowrap; text-align: right">946.24 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;15.85%</td>
    <td style="white-space: nowrap; text-align: right">934 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1374.00 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">GET, 16 KiB representation</td>
    <td style="white-space: nowrap; text-align: right">0.41 K</td>
    <td style="white-space: nowrap; text-align: right">2467.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.11%</td>
    <td style="white-space: nowrap; text-align: right">2450.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">3234.54 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">PUT, 16 KiB body</td>
    <td style="white-space: nowrap; text-align: right">0.23 K</td>
    <td style="white-space: nowrap; text-align: right">4402.74 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;54.19%</td>
    <td style="white-space: nowrap; text-align: right">4306.27 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5769.02 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">GET, 512-byte representation</td>
    <td style="white-space: nowrap;text-align: right">1.68 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">GET, 64-byte representation</td>
    <td style="white-space: nowrap; text-align: right">1.63 K</td>
    <td style="white-space: nowrap; text-align: right">1.03x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">PUT, 512-byte body</td>
    <td style="white-space: nowrap; text-align: right">1.06 K</td>
    <td style="white-space: nowrap; text-align: right">1.59x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">GET, 16 KiB representation</td>
    <td style="white-space: nowrap; text-align: right">0.41 K</td>
    <td style="white-space: nowrap; text-align: right">4.15x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">PUT, 16 KiB body</td>
    <td style="white-space: nowrap; text-align: right">0.23 K</td>
    <td style="white-space: nowrap; text-align: right">7.41x</td>
  </tr>

</table>