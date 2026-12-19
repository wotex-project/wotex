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
    <td style="white-space: nowrap; text-align: right">14.24 K</td>
    <td style="white-space: nowrap; text-align: right">70.20 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;6.33%</td>
    <td style="white-space: nowrap; text-align: right">69.75 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">83.92 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">review four exchanges</td>
    <td style="white-space: nowrap; text-align: right">8.60 K</td>
    <td style="white-space: nowrap; text-align: right">116.24 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;4.71%</td>
    <td style="white-space: nowrap; text-align: right">115.21 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">136.13 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse the missing final reply</td>
    <td style="white-space: nowrap; text-align: right">7.98 K</td>
    <td style="white-space: nowrap; text-align: right">125.24 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;8.43%</td>
    <td style="white-space: nowrap; text-align: right">123.29 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">164.28 &micro;s</td>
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
    <td style="white-space: nowrap;text-align: right">14.24 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">review four exchanges</td>
    <td style="white-space: nowrap; text-align: right">8.60 K</td>
    <td style="white-space: nowrap; text-align: right">1.66x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">refuse the missing final reply</td>
    <td style="white-space: nowrap; text-align: right">7.98 K</td>
    <td style="white-space: nowrap; text-align: right">1.78x</td>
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
    <td style="white-space: nowrap">review four exchanges</td>
    <td style="white-space: nowrap">120.66 KB</td>
    <td>1.61x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">refuse the missing final reply</td>
    <td style="white-space: nowrap">118.30 KB</td>
    <td>1.58x</td>
  </tr>
</table>