# Offline RTSP control review

Includes pin, descriptor, service and time checks. The recorded control messages are already separated. No network or media processing.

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
    <td style="white-space: nowrap">refuse a changed token</td>
    <td style="white-space: nowrap; text-align: right">15.08 K</td>
    <td style="white-space: nowrap; text-align: right">66.30 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;7.40%</td>
    <td style="white-space: nowrap; text-align: right">65.25 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">82.33 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse the missing final reply</td>
    <td style="white-space: nowrap; text-align: right">8.96 K</td>
    <td style="white-space: nowrap; text-align: right">111.55 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;5.36%</td>
    <td style="white-space: nowrap; text-align: right">110.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">139.04 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">review four exchanges</td>
    <td style="white-space: nowrap; text-align: right">8.53 K</td>
    <td style="white-space: nowrap; text-align: right">117.20 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.71%</td>
    <td style="white-space: nowrap; text-align: right">115.54 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">143.36 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">refuse a changed token</td>
    <td style="white-space: nowrap;text-align: right">15.08 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse the missing final reply</td>
    <td style="white-space: nowrap; text-align: right">8.96 K</td>
    <td style="white-space: nowrap; text-align: right">1.68x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">review four exchanges</td>
    <td style="white-space: nowrap; text-align: right">8.53 K</td>
    <td style="white-space: nowrap; text-align: right">1.77x</td>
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
    <td style="white-space: nowrap">refuse a changed token</td>
    <td style="white-space: nowrap">74.97 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse the missing final reply</td>
    <td style="white-space: nowrap">118.30 KB</td>
    <td>1.58x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">review four exchanges</td>
    <td style="white-space: nowrap">120.66 KB</td>
    <td>1.61x</td>
  </tr>
</table>