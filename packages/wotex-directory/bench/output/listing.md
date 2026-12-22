# Keyset listing

`Wotex.Directory.list/3` over 400 registered Thing Descriptions with four
Properties each, for page limits of one, 50 (the default) and 200 (the
maximum). The continuation page decodes the opaque cursor issued by the
first page. The in-process repository builds each page from an immutable
sorted snapshot with `Wotex.Directory.Page.new/1`; page construction and
the Directory's own page validation both check every entry, including its
Thing Description, before the shared retrieval time is assigned.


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



__Input: 1 entry per page__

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
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap; text-align: right">9.68 K</td>
    <td style="white-space: nowrap; text-align: right">103.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;10.38%</td>
    <td style="white-space: nowrap; text-align: right">104.63 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">127.72 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap; text-align: right">8.60 K</td>
    <td style="white-space: nowrap; text-align: right">116.28 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.03%</td>
    <td style="white-space: nowrap; text-align: right">118.79 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">134.35 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap;text-align: right">9.68 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap; text-align: right">8.60 K</td>
    <td style="white-space: nowrap; text-align: right">1.13x</td>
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
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap">238.99 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap">247.03 KB</td>
    <td>1.03x</td>
  </tr>
</table>



__Input: 200 entries per page (maximum)__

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
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap; text-align: right">52.27</td>
    <td style="white-space: nowrap; text-align: right">19.13 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;0.94%</td>
    <td style="white-space: nowrap; text-align: right">19.11 ms</td>
    <td style="white-space: nowrap; text-align: right">20.14 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap; text-align: right">51.63</td>
    <td style="white-space: nowrap; text-align: right">19.37 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;3.13%</td>
    <td style="white-space: nowrap; text-align: right">19.29 ms</td>
    <td style="white-space: nowrap; text-align: right">23.85 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap;text-align: right">52.27</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap; text-align: right">51.63</td>
    <td style="white-space: nowrap; text-align: right">1.01x</td>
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
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap">45.39 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap">45.38 MB</td>
    <td>1.0x</td>
  </tr>
</table>



__Input: 50 entries per page (default)__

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
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap; text-align: right">206.00</td>
    <td style="white-space: nowrap; text-align: right">4.85 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.75%</td>
    <td style="white-space: nowrap; text-align: right">4.83 ms</td>
    <td style="white-space: nowrap; text-align: right">5.21 ms</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap; text-align: right">205.97</td>
    <td style="white-space: nowrap; text-align: right">4.86 ms</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;1.92%</td>
    <td style="white-space: nowrap; text-align: right">4.82 ms</td>
    <td style="white-space: nowrap; text-align: right">5.16 ms</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap;text-align: right">206.00</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap; text-align: right">205.97</td>
    <td style="white-space: nowrap; text-align: right">1.0x</td>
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
    <td style="white-space: nowrap">first page</td>
    <td style="white-space: nowrap">11.35 MB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">continuation page (cursor)</td>
    <td style="white-space: nowrap">11.36 MB</td>
    <td>1.0x</td>
  </tr>
</table>