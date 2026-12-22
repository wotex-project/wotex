# Wotex Zigbee coordinator owner

One negotiated owner over an in-memory serial adapter that answers immediately: command and AF admission round trips, and one maximum event queue received as a single chunk and drained. UART and radio time are absent.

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
    <td style="white-space: nowrap">command round trip</td>
    <td style="white-space: nowrap; text-align: right">472.18 K</td>
    <td style="white-space: nowrap; text-align: right">2.12 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;277.33%</td>
    <td style="white-space: nowrap; text-align: right">1.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.96 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">AF data admission</td>
    <td style="white-space: nowrap; text-align: right">392.65 K</td>
    <td style="white-space: nowrap; text-align: right">2.55 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;167.30%</td>
    <td style="white-space: nowrap; text-align: right">2.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">4 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">1,024 coalesced reports</td>
    <td style="white-space: nowrap; text-align: right">2.13 K</td>
    <td style="white-space: nowrap; text-align: right">469.31 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.66%</td>
    <td style="white-space: nowrap; text-align: right">452.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">604.25 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">command round trip</td>
    <td style="white-space: nowrap;text-align: right">472.18 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">AF data admission</td>
    <td style="white-space: nowrap; text-align: right">392.65 K</td>
    <td style="white-space: nowrap; text-align: right">1.2x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">1,024 coalesced reports</td>
    <td style="white-space: nowrap; text-align: right">2.13 K</td>
    <td style="white-space: nowrap; text-align: right">221.6x</td>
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
    <td style="white-space: nowrap">command round trip</td>
    <td style="white-space: nowrap">600 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">AF data admission</td>
    <td style="white-space: nowrap">1280 B</td>
    <td>2.13x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">1,024 coalesced reports</td>
    <td style="white-space: nowrap">208 B</td>
    <td>0.35x</td>
  </tr>
</table>