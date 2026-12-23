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
    <td style="white-space: nowrap; text-align: right">535.45 K</td>
    <td style="white-space: nowrap; text-align: right">1.87 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;284.89%</td>
    <td style="white-space: nowrap; text-align: right">1.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">3.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">AF data admission</td>
    <td style="white-space: nowrap; text-align: right">412.41 K</td>
    <td style="white-space: nowrap; text-align: right">2.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;155.09%</td>
    <td style="white-space: nowrap; text-align: right">2.33 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">3.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">1,024 coalesced reports</td>
    <td style="white-space: nowrap; text-align: right">2.08 K</td>
    <td style="white-space: nowrap; text-align: right">480.66 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.50%</td>
    <td style="white-space: nowrap; text-align: right">467.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">635.16 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">535.45 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">AF data admission</td>
    <td style="white-space: nowrap; text-align: right">412.41 K</td>
    <td style="white-space: nowrap; text-align: right">1.3x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">1,024 coalesced reports</td>
    <td style="white-space: nowrap; text-align: right">2.08 K</td>
    <td style="white-space: nowrap; text-align: right">257.37x</td>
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