# SSE parser

`Wotex.Lab.Adapters.HTTP.SSE.Parser.feed/2` with one event of 4, 64 or 256
KiB that arrives in pieces of 16 bytes. `one long line` is a single `data`
line; `many data lines` has one `data: x` line for every 8 bytes.

A server decides how large an event is and how it is cut, so the time
should grow with the size and not faster. Both jobs must return exactly
one event.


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



__Input: 256 KiB__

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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap; text-align: right">120.05</td>
    <td style="white-space: nowrap; text-align: right">8.33 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.85%</td>
    <td style="white-space: nowrap; text-align: right">8.17 ms</td>
    <td style="white-space: nowrap; text-align: right">9.75 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">32.12</td>
    <td style="white-space: nowrap; text-align: right">31.14 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.33%</td>
    <td style="white-space: nowrap; text-align: right">31.03 ms</td>
    <td style="white-space: nowrap; text-align: right">37.85 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap;text-align: right">120.05</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">32.12</td>
    <td style="white-space: nowrap; text-align: right">3.74x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">5.75 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">25.91 MB</td>
    <td>4.51x</td>
  </tr>
</table>



__Input: 4 KiB__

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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap; text-align: right">7.89 K</td>
    <td style="white-space: nowrap; text-align: right">126.67 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.81%</td>
    <td style="white-space: nowrap; text-align: right">125.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">160.01 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">2.15 K</td>
    <td style="white-space: nowrap; text-align: right">464.76 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.11%</td>
    <td style="white-space: nowrap; text-align: right">458 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">595.55 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap;text-align: right">7.89 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">2.15 K</td>
    <td style="white-space: nowrap; text-align: right">3.67x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">93.30 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">428.48 KB</td>
    <td>4.59x</td>
  </tr>
</table>



__Input: 64 KiB__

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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap; text-align: right">507.21</td>
    <td style="white-space: nowrap; text-align: right">1.97 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.07%</td>
    <td style="white-space: nowrap; text-align: right">1.97 ms</td>
    <td style="white-space: nowrap; text-align: right">2.12 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">134.54</td>
    <td style="white-space: nowrap; text-align: right">7.43 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.55%</td>
    <td style="white-space: nowrap; text-align: right">7.39 ms</td>
    <td style="white-space: nowrap; text-align: right">8.07 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap;text-align: right">507.21</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">134.54</td>
    <td style="white-space: nowrap; text-align: right">3.77x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">1.44 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">6.56 MB</td>
    <td>4.57x</td>
  </tr>
</table>