# SSE parser

`Wotex.Lab.Adapters.HTTP.SSE.Parser.feed/2` with one event of 4, 64 or 256
KiB that arrives in pieces of 16 or 512 bytes. `one long line` is a single `data`
line. `many data lines` uses repeated `data: x` lines.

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



__Input: 256 KiB in 16-byte pieces__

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
    <td style="white-space: nowrap; text-align: right">575.11</td>
    <td style="white-space: nowrap; text-align: right">1.74 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;11.19%</td>
    <td style="white-space: nowrap; text-align: right">1.74 ms</td>
    <td style="white-space: nowrap; text-align: right">2.05 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">141.67</td>
    <td style="white-space: nowrap; text-align: right">7.06 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.83%</td>
    <td style="white-space: nowrap; text-align: right">7.06 ms</td>
    <td style="white-space: nowrap; text-align: right">8.80 ms</td>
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
    <td style="white-space: nowrap;text-align: right">575.11</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">141.67</td>
    <td style="white-space: nowrap; text-align: right">4.06x</td>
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
    <td style="white-space: nowrap">3.75 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">17.98 MB</td>
    <td>4.79x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">510.48 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">759.88 K</td>
    <td>1.49x</td>
  </tr>
</table>


__Input: 256 KiB in 512-byte pieces__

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
    <td style="white-space: nowrap; text-align: right">1.42 K</td>
    <td style="white-space: nowrap; text-align: right">0.70 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.63%</td>
    <td style="white-space: nowrap; text-align: right">0.70 ms</td>
    <td style="white-space: nowrap; text-align: right">0.81 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">0.106 K</td>
    <td style="white-space: nowrap; text-align: right">9.45 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.38%</td>
    <td style="white-space: nowrap; text-align: right">9.46 ms</td>
    <td style="white-space: nowrap; text-align: right">10.45 ms</td>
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
    <td style="white-space: nowrap;text-align: right">1.42 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">0.106 K</td>
    <td style="white-space: nowrap; text-align: right">13.42x</td>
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
    <td style="white-space: nowrap">0.118 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">14.92 MB</td>
    <td>126.14x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">334.38 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">594.24 K</td>
    <td>1.78x</td>
  </tr>
</table>


__Input: 4 KiB in 16-byte pieces__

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
    <td style="white-space: nowrap; text-align: right">47.98 K</td>
    <td style="white-space: nowrap; text-align: right">20.84 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;16.89%</td>
    <td style="white-space: nowrap; text-align: right">20.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">30.71 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">13.70 K</td>
    <td style="white-space: nowrap; text-align: right">73.01 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;19.58%</td>
    <td style="white-space: nowrap; text-align: right">69.96 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">121.74 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">47.98 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">13.70 K</td>
    <td style="white-space: nowrap; text-align: right">3.5x</td>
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
    <td style="white-space: nowrap">61.13 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">296.30 KB</td>
    <td>4.85x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">8.22 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">12.51 K</td>
    <td>1.52x</td>
  </tr>
</table>


__Input: 4 KiB in 512-byte pieces__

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
    <td style="white-space: nowrap; text-align: right">88.10 K</td>
    <td style="white-space: nowrap; text-align: right">11.35 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;34.75%</td>
    <td style="white-space: nowrap; text-align: right">10.92 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">22.37 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">21.87 K</td>
    <td style="white-space: nowrap; text-align: right">45.72 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;20.51%</td>
    <td style="white-space: nowrap; text-align: right">43.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">78.12 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">88.10 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">21.87 K</td>
    <td style="white-space: nowrap; text-align: right">4.03x</td>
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
    <td style="white-space: nowrap">3 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">228.38 KB</td>
    <td>76.13x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">5.29 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">10.50 K</td>
    <td>1.98x</td>
  </tr>
</table>


__Input: 64 KiB in 16-byte pieces__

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
    <td style="white-space: nowrap; text-align: right">2.93 K</td>
    <td style="white-space: nowrap; text-align: right">0.34 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;14.54%</td>
    <td style="white-space: nowrap; text-align: right">0.32 ms</td>
    <td style="white-space: nowrap; text-align: right">0.48 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">0.74 K</td>
    <td style="white-space: nowrap; text-align: right">1.35 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.78%</td>
    <td style="white-space: nowrap; text-align: right">1.33 ms</td>
    <td style="white-space: nowrap; text-align: right">1.77 ms</td>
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
    <td style="white-space: nowrap;text-align: right">2.93 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">0.74 K</td>
    <td style="white-space: nowrap; text-align: right">3.96x</td>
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
    <td style="white-space: nowrap">0.94 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">4.39 MB</td>
    <td>4.67x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">129.88 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">196.54 K</td>
    <td>1.51x</td>
  </tr>
</table>


__Input: 64 KiB in 512-byte pieces__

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
    <td style="white-space: nowrap; text-align: right">5.48 K</td>
    <td style="white-space: nowrap; text-align: right">0.182 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;12.85%</td>
    <td style="white-space: nowrap; text-align: right">0.180 ms</td>
    <td style="white-space: nowrap; text-align: right">0.22 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">0.57 K</td>
    <td style="white-space: nowrap; text-align: right">1.75 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.46%</td>
    <td style="white-space: nowrap; text-align: right">1.74 ms</td>
    <td style="white-space: nowrap; text-align: right">2.12 ms</td>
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
    <td style="white-space: nowrap;text-align: right">5.48 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap; text-align: right">0.57 K</td>
    <td style="white-space: nowrap; text-align: right">9.61x</td>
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
    <td style="white-space: nowrap">0.0304 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">3.53 MB</td>
    <td>116.21x</td>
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
    <td style="white-space: nowrap">one long line</td>
    <td style="white-space: nowrap">83.52 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">many data lines</td>
    <td style="white-space: nowrap">160.03 K</td>
    <td>1.92x</td>
  </tr>
</table>