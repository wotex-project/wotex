# UDP loopback datagrams

Complete send and receive through a caller-owned IPv4 loopback socket.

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



__Input: bytes_64__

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
    <td style="white-space: nowrap">send and receive a complete loopback datagram</td>
    <td style="white-space: nowrap; text-align: right">45.03 K</td>
    <td style="white-space: nowrap; text-align: right">22.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.68%</td>
    <td style="white-space: nowrap; text-align: right">22.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">33.08 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">send and receive a complete loopback datagram</td>
    <td style="white-space: nowrap;text-align: right">45.03 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">send and receive a complete loopback datagram</td>
    <td style="white-space: nowrap">2.87 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>



__Input: bytes_1472__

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
    <td style="white-space: nowrap">send and receive a complete loopback datagram</td>
    <td style="white-space: nowrap; text-align: right">43.75 K</td>
    <td style="white-space: nowrap; text-align: right">22.85 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.44%</td>
    <td style="white-space: nowrap; text-align: right">22.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">34.13 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">send and receive a complete loopback datagram</td>
    <td style="white-space: nowrap;text-align: right">43.75 K</td>
    <td>&nbsp;</td>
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
    <td style="white-space: nowrap">send and receive a complete loopback datagram</td>
    <td style="white-space: nowrap">2.86 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>