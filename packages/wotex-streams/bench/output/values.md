# Stream value validation

One track with a four-byte payload and no protocol or media processing.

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
    <td style="white-space: nowrap">validate descriptor</td>
    <td style="white-space: nowrap; text-align: right">71.22 K</td>
    <td style="white-space: nowrap; text-align: right">14.04 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;27.30%</td>
    <td style="white-space: nowrap; text-align: right">13.08 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">35.08 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate frame</td>
    <td style="white-space: nowrap; text-align: right">50.96 K</td>
    <td style="white-space: nowrap; text-align: right">19.62 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;21.62%</td>
    <td style="white-space: nowrap; text-align: right">18.46 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">44.59 &micro;s</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate status</td>
    <td style="white-space: nowrap; text-align: right">32.72 K</td>
    <td style="white-space: nowrap; text-align: right">30.56 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">&plusmn;13.17%</td>
    <td style="white-space: nowrap; text-align: right">29.38 &micro;s</td>
    <td style="white-space: nowrap; text-align: right">41 &micro;s</td>
  </tr>

</table>


Run Time Comparison

<table style="width: 1%">
  <tr>
    <th>Name</th>
    <th style="text-align: right">IPS</th>
    <th style="text-align: right">Slower</th>
  <tr>
    <td style="white-space: nowrap">validate descriptor</td>
    <td style="white-space: nowrap;text-align: right">71.22 K</td>
    <td>&nbsp;</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate frame</td>
    <td style="white-space: nowrap; text-align: right">50.96 K</td>
    <td style="white-space: nowrap; text-align: right">1.4x</td>
  </tr>

  <tr>
    <td style="white-space: nowrap">validate status</td>
    <td style="white-space: nowrap; text-align: right">32.72 K</td>
    <td style="white-space: nowrap; text-align: right">2.18x</td>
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
    <td style="white-space: nowrap">validate descriptor</td>
    <td style="white-space: nowrap">16.36 KB</td>
    <td>&nbsp;</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate frame</td>
    <td style="white-space: nowrap">24.62 KB</td>
    <td>1.5x</td>
  </tr>
    <tr>
    <td style="white-space: nowrap">validate status</td>
    <td style="white-space: nowrap">37.31 KB</td>
    <td>2.28x</td>
  </tr>
</table>