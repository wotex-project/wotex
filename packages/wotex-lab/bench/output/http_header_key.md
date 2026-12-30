# HTTPS header keys

Select one API key and prepare an HTTP request with an existing
Accept field. The short case uses a 32-byte value. The maximum case
uses a 64-byte field and a 4096-byte value. The rejected Form has a
different HTTPS origin and fails before lookup. Input construction,
TLS and network I/O are outside the measurement.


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
    <td style="white-space: nowrap">2</td>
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



__Input: maximum__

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
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap; text-align: right">301.64 K</td>
    <td style="white-space: nowrap; text-align: right">3.32 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;179.85%</td>
    <td style="white-space: nowrap; text-align: right">3.13 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap; text-align: right">35.85 K</td>
    <td style="white-space: nowrap; text-align: right">27.90 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;17.27%</td>
    <td style="white-space: nowrap; text-align: right">27.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">45.29 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap;text-align: right">301.64 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap; text-align: right">35.85 K</td>
    <td style="white-space: nowrap; text-align: right">8.42x</td>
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
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap">5.70 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap">12.63 KB</td>
    <td>2.22x</td>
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
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap">1 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap">6.09 K</td>
    <td>6.09x</td>
  </tr>
</table>


__Input: typical__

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
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap; text-align: right">346.75 K</td>
    <td style="white-space: nowrap; text-align: right">2.88 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;206.37%</td>
    <td style="white-space: nowrap; text-align: right">2.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">5 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap; text-align: right">108.45 K</td>
    <td style="white-space: nowrap; text-align: right">9.22 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;61.09%</td>
    <td style="white-space: nowrap; text-align: right">8.42 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">33.83 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap;text-align: right">346.75 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap; text-align: right">108.45 K</td>
    <td style="white-space: nowrap; text-align: right">3.2x</td>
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
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap">4.75 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap">10.02 KB</td>
    <td>2.11x</td>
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
    <td style="white-space: nowrap">reject different origin</td>
    <td style="white-space: nowrap">0.88 K</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">resolve and add header</td>
    <td style="white-space: nowrap">1.33 K</td>
    <td>1.51x</td>
  </tr>
</table>