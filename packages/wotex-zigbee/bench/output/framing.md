# Wotex Zigbee serial framing

One bounded serial chunk at the default 4,096 byte and maximum 65,536 byte buffers: coalesced AF reports, bytes without a start marker, overlapping invalid headers and valid headers with incorrect checksums. No serial device is involved.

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
    <td style="white-space: nowrap; text-align: right">3.18 K</td>
    <td style="white-space: nowrap; text-align: right">314.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;390.52%</td>
    <td style="white-space: nowrap; text-align: right">174.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">3366.15 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">3.18 K</td>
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
    <td style="white-space: nowrap">210.46 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">50.12 K</td>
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
    <td style="white-space: nowrap; text-align: right">66.21</td>
    <td style="white-space: nowrap; text-align: right">15.10 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;123.91%</td>
    <td style="white-space: nowrap; text-align: right">8.14 ms</td>
    <td style="white-space: nowrap; text-align: right">85.99 ms</td>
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
    <td style="white-space: nowrap;text-align: right">66.21</td>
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
    <td style="white-space: nowrap">3.49 MB</td>
    <td>&nbsp;</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">851.10 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: bad headers, 4 KiB__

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
    <td style="white-space: nowrap; text-align: right">2.14 K</td>
    <td style="white-space: nowrap; text-align: right">466.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;790.99%</td>
    <td style="white-space: nowrap; text-align: right">101.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">8316.61 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">2.14 K</td>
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
    <td style="white-space: nowrap">172.92 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">10.70 K</td>
    <td>&nbsp;</td>
  </tr>
</table>


__Input: bad headers, 64 KiB__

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
    <td style="white-space: nowrap; text-align: right">183.72</td>
    <td style="white-space: nowrap; text-align: right">5.44 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;158.33%</td>
    <td style="white-space: nowrap; text-align: right">3.00 ms</td>
    <td style="white-space: nowrap; text-align: right">45.99 ms</td>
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
    <td style="white-space: nowrap;text-align: right">183.72</td>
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
    <td style="white-space: nowrap">2.86 MB</td>
    <td>&nbsp;</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">181.42 K</td>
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
    <td style="white-space: nowrap; text-align: right">115.88 K</td>
    <td style="white-space: nowrap; text-align: right">8.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3577.19%</td>
    <td style="white-space: nowrap; text-align: right">2.83 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">12.46 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">115.88 K</td>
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
    <td style="white-space: nowrap">184 B</td>
    <td>&nbsp;</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">890</td>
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
    <td style="white-space: nowrap; text-align: right">124.09 K</td>
    <td style="white-space: nowrap; text-align: right">8.06 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;435.89%</td>
    <td style="white-space: nowrap; text-align: right">6.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">20.54 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">124.09 K</td>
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
    <td style="white-space: nowrap">36.31 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">2.86 K</td>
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
    <td style="white-space: nowrap; text-align: right">3.54 K</td>
    <td style="white-space: nowrap; text-align: right">282.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;238.11%</td>
    <td style="white-space: nowrap; text-align: right">174.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">2833.82 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">3.54 K</td>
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
    <td style="white-space: nowrap">558 KB</td>
    <td>&nbsp;</td>
  </tr>
</table>



Reduction Count

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">Average</th>
    <th style="text-align: right">Factor</th>
  </tr>
  <tr>
    <td style="white-space: nowrap">feed</td>
    <td style="white-space: nowrap">44.00 K</td>
    <td>&nbsp;</td>
  </tr>
</table>