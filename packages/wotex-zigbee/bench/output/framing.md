# Wotex Zigbee serial framing

One bounded serial chunk at the default 4,096 byte and maximum 65,536 byte buffers: coalesced AF reports, bytes without a start marker, and overlapping frame candidates that all fail their checksum. No serial device is involved.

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



__Input: bad checksums, 4 KiB__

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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap; text-align: right">3.43 K</td>
    <td style="white-space: nowrap; text-align: right">291.53 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.96%</td>
    <td style="white-space: nowrap; text-align: right">282.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">406.29 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap;text-align: right">3.43 K</td>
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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">503.55 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>



__Input: bad checksums, 64 KiB__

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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap; text-align: right">210.08</td>
    <td style="white-space: nowrap; text-align: right">4.76 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.78%</td>
    <td style="white-space: nowrap; text-align: right">4.67 ms</td>
    <td style="white-space: nowrap; text-align: right">5.96 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap;text-align: right">210.08</td>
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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">8.34 MB</td>
    <td>&nbsp;</td>
  </tr>
</table>



__Input: noise, 64 KiB__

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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap; text-align: right">504.49 K</td>
    <td style="white-space: nowrap; text-align: right">1.98 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;349.15%</td>
    <td style="white-space: nowrap; text-align: right">1.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2.88 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap;text-align: right">504.49 K</td>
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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">104 B</td>
    <td>&nbsp;</td>
  </tr>
</table>



__Input: reports, 4 KiB__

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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap; text-align: right">73.00 K</td>
    <td style="white-space: nowrap; text-align: right">13.70 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;182.49%</td>
    <td style="white-space: nowrap; text-align: right">12.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">20.46 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap;text-align: right">73.00 K</td>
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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">44.75 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>



__Input: reports, 64 KiB__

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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap; text-align: right">4.16 K</td>
    <td style="white-space: nowrap; text-align: right">240.57 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.44%</td>
    <td style="white-space: nowrap; text-align: right">236.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">325.58 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap;text-align: right">4.16 K</td>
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
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">716.75 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>