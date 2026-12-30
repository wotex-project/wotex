# JSON source string limits

Each input holds one string. The byte limit includes escape spelling
and excludes the opening and closing quotation marks. Accepted cases
include decoding. Refusal occurs in the preflight scan.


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



__Input: 128 KiB UTF-8__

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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap; text-align: right">3.45 K</td>
    <td style="white-space: nowrap; text-align: right">290.14 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;9.01%</td>
    <td style="white-space: nowrap; text-align: right">286.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">364.27 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap; text-align: right">2.09 K</td>
    <td style="white-space: nowrap; text-align: right">478.41 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.74%</td>
    <td style="white-space: nowrap; text-align: right">475.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">555.35 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap;text-align: right">3.45 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap; text-align: right">2.09 K</td>
    <td style="white-space: nowrap; text-align: right">1.65x</td>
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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap">568 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap">784 B</td>
    <td>1.38x</td>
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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap">49.22 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap">82.06 K</td>
    <td>1.67x</td>
  </tr>
</table>


__Input: 16 KiB alternating with escapes__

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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap; text-align: right">18.20 K</td>
    <td style="white-space: nowrap; text-align: right">54.94 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.58%</td>
    <td style="white-space: nowrap; text-align: right">51.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">84.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap; text-align: right">2.98 K</td>
    <td style="white-space: nowrap; text-align: right">335.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;81.00%</td>
    <td style="white-space: nowrap; text-align: right">290.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">1228.11 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap;text-align: right">18.20 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap; text-align: right">2.98 K</td>
    <td style="white-space: nowrap; text-align: right">6.11x</td>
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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap">0.55 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap">256.79 KB</td>
    <td>462.94x</td>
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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap">19.95 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap">60.20 K</td>
    <td>3.02x</td>
  </tr>
</table>


__Input: 256 KiB plain text__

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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap; text-align: right">4.28 K</td>
    <td style="white-space: nowrap; text-align: right">233.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.94%</td>
    <td style="white-space: nowrap; text-align: right">223.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">285.57 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap; text-align: right">1.58 K</td>
    <td style="white-space: nowrap; text-align: right">634.07 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.87%</td>
    <td style="white-space: nowrap; text-align: right">659.69 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">796.72 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap;text-align: right">4.28 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap; text-align: right">1.58 K</td>
    <td style="white-space: nowrap; text-align: right">2.72x</td>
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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap">568 B</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap">712 B</td>
    <td>1.25x</td>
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
    <td style="white-space: nowrap">refuse one source byte over limit</td>
    <td style="white-space: nowrap">70.28 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">accept at lexical byte limit</td>
    <td style="white-space: nowrap">332.99 K</td>
    <td>4.74x</td>
  </tr>
</table>